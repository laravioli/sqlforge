"""The session: the test database, and each statement's run and observations, cached."""

from __future__ import annotations

import random
import re
from dataclasses import dataclass, field

import asyncpg
import pytest
from pglast.parser import split

from sqlforge.structures import TransformedSQL

from . import data, oracle, pipeline
from .claims import Claim
from .corpus import CATALOG, FIXTURES, statements
from .db import Db
from .pipeline import Run

DB = FIXTURES / "db"
FIRST = "schema"
SCHEMAS = [
    "public", "app", "store", "rv", "shop", "fz", "pz", "cmp", "fx", "shadow", "ext",
    "ext_shadow", "ext_agg", "ext_ops", "s2", "zz_sqlglot", "foo", "zz_names",
    "parser_tables", "intro", "tree_map", "setop_casts", "domain_rows", "user_eq",
    "domain_casts",
]  # fmt: skip
_DIRECTIVE = re.compile(r"--\s*([a-z_]+):\s?(.*)$")
# the data sets an expectation runs on while it allows an outcome no run showed: 30
# left 406 of the 755 such queries 6 leave (2026-12-17; sets built with every nullable
# column NULL, or none, or one row, witnessed 10 more)
WITNESS_SETS = 30


class Suite:
    def __init__(self, dsn: str, datasets: int, seed: int) -> None:
        self.dsn, self.datasets, self.seed = dsn, datasets, seed
        self.db = Db(dsn)
        self.features = self._features()
        self._load_database()
        self.tables, self.types = data.catalog(self.db, SCHEMAS)
        self.notnull = oracle.NotNullColumns(self.db)
        self.runs: dict[str, Run] = {}
        self.seen: dict[str, oracle.Observed] = {}
        self.seen_claims: dict[str, oracle.Observed] = {}

    def _features(self) -> set[str]:
        catalog = statements(CATALOG)
        version = self.db.fetchval(catalog["server_version"])
        out = {f"pg{v}" for v in (17, 18) if version >= v * 10000}
        if self.db.fetchval(catalog["has_file_fdw"]):
            out.add("fdw")
        return out

    def _load_database(self) -> None:
        files = sorted(
            DB.glob("*.sql"), key=lambda p: (not p.stem.startswith(FIRST), p.name)
        )
        for path in files:
            text = path.read_text()
            if self._lacks(_directives(text.split("\n", 1)[0])):
                continue
            for cut in split(text, with_parser=False, only_slices=True):
                statement = text[cut]
                directives = _directives(statement)
                if self._lacks(directives):
                    continue
                try:
                    self.db.execute(statement)
                except asyncpg.PostgresError as e:
                    if "may_fail" not in directives:
                        raise RuntimeError(f"{path.name}: {e}\n{statement}") from e

    def _lacks(self, directives: dict[str, str]) -> bool:
        needs = set(directives.get("requires", "").replace(",", " ").split())
        return bool(needs - self.features)

    def require(self, needs: set[str]) -> None:
        if missing := needs - self.features:
            pytest.skip(f"needs {', '.join(sorted(missing))}")

    def run(
        self, todo: dict[str, tuple[TransformedSQL, tuple[str, ...]]]
    ) -> dict[str, Run]:
        """id -> (statement, search path)"""
        groups: dict[tuple[str, ...], dict[str, TransformedSQL]] = {}
        for sid, (sql, path) in todo.items():
            if sid not in self.runs:
                groups.setdefault(path, {})[sid] = sql
        for path, group in groups.items():
            self.runs.update(pipeline.analyze(self.dsn, group, path))
        return {sid: self.runs[sid] for sid in todo}

    def observe(
        self,
        todo: dict[str, tuple[str, tuple[str, ...], list[str] | None]],
        claims: dict[str, list[Claim]] | None = None,
        witnesses: dict[str, list[tuple[str, list[str]]]] | None = None,
    ) -> dict[str, oracle.Observed]:
        """id -> (statement, search path, given parameters), after run(). Without
        `claims`, only the statements the engine read; with them, every statement
        PostgreSQL prepares, checked against those claims, and the outcomes they allow
        looked for (README.md, "How the expectations are written"): on `witnesses`
        (id -> each run's statements and parameters), then on more data sets"""
        seen = self.seen if claims is None else self.seen_claims
        pending = {
            sid: _Pending(
                sql,
                path,
                given,
                run,
                run.claims if claims is None else claims[sid],
                oracle.modifies(sql),
            )
            for sid, (sql, path, given) in todo.items()
            if sid not in seen
            and (run := self.runs[sid]).pg_error is None
            and (claims is not None or run.status == "ok")
        }
        seen.update({sid: p.seen for sid, p in pending.items()})
        for k in range(self.datasets):
            if not pending:
                break
            data.load(self.db, self.tables, self.types, self.seed * 1000 + k)
            self._probe(pending, k)
        if claims is not None:
            self._witness(pending, witnesses or {})
            # more data sets, for the claims that still allow an outcome no run showed
            for k in range(self.datasets, WITNESS_SETS):
                pending = {
                    sid: p
                    for sid, p in pending.items()
                    if oracle.unwitnessed(p.claims, p.seen)
                }
                if not pending:
                    break
                data.load(self.db, self.tables, self.types, self.seed * 1000 + k)
                self._probe(pending, k)
        return {sid: seen.get(sid, oracle.Observed()) for sid in todo}

    def _probe(self, pending: dict[str, _Pending], k: int) -> None:
        """each statement on the k-th data set, loaded"""
        for sid, p in pending.items():
            if p.path:
                self.db.execute(f"SET search_path = {', '.join(p.path)}")
            rng = random.Random(f"{self.seed}:{k}:{sid}")
            # a data-modifying statement leaves the data set as it was
            if p.dml:
                self.db.execute("BEGIN")
            try:
                p.observe(self.db, self.notnull, rng, p.given)
            finally:
                if p.dml:
                    self.db.execute("ROLLBACK")
            if p.path:
                self.db.execute(statements(CATALOG)["reset_search_path"])

    def _witness(
        self,
        pending: dict[str, _Pending],
        witnesses: dict[str, list[tuple[str, list[str]]]],
    ) -> None:
        """each witness on the empty data set, in a transaction rolled back: its
        statements, then its query, on the query's search path"""
        todo = {sid: w for sid, w in witnesses.items() if sid in pending}
        if not todo:
            return
        data.clear(self.db, self.tables)
        for sid, runs in todo.items():
            p = pending[sid]
            for i, (statements_, given) in enumerate(runs, 1):
                self.db.execute("BEGIN")
                try:
                    if p.path:
                        # a SET in a transaction rolled back ends with it
                        self.db.execute(f"SET search_path = {', '.join(p.path)}")
                    # none: the parameters alone are the witness
                    if statements_:
                        self.db.execute(statements_)
                    failed = p.observe(self.db, self.notnull, random.Random(0), given)
                    error = failed and f"the query fails: {failed}"
                except asyncpg.PostgresError as e:
                    error = f"its statements fail: {str(e).splitlines()[0]}"
                finally:
                    self.db.execute("ROLLBACK")
                if error:
                    p.seen.witness_errors.append(f"witness {i}: {error}")


@dataclass
class _Pending:
    """a statement observe() runs: its text, search path, given parameters and run, the
    claims checked, whether it modifies data, and what its runs showed"""

    sql: str
    path: tuple[str, ...]
    given: list[str] | None
    run: Run
    claims: list[Claim]
    dml: bool
    seen: oracle.Observed = field(default_factory=oracle.Observed)

    def observe(
        self,
        db: Db,
        notnull: oracle.NotNullColumns,
        rng: random.Random,
        given: list[str] | None,
    ) -> str | None:
        """one run on the data loaded, its parameters bound; PostgreSQL's error if it
        fails"""
        bound = oracle.bind(self.sql, self.run.params, rng, given)
        return oracle.observe(
            db, bound, self.claims, self.run.arrays, notnull, self.seen, self.dml
        )


def _directives(text: str) -> dict[str, str]:
    """the `-- key: value` lines of a statement's leading comments"""
    out = {}
    for line in text.splitlines():
        stripped = line.strip()
        if stripped and not stripped.startswith("--"):
            break
        if m := _DIRECTIVE.match(stripped):
            out[m[1]] = m[2].strip()
    return out
