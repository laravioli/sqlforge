"""The queries of fixtures/, read by sqlforge's loader and rewritten by sqlforge."""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from functools import cache
from pathlib import Path

import pytest
from pglast import ast, parse_sql
from pglast.parser import ParseError

from sqlforge.config import Config
from sqlforge.errors import DriverError, LoaderError
from sqlforge.loader import META_PATTERN, load_sql
from sqlforge.structures import SQL, TransformedSQL

TESTS = Path(__file__).resolve().parents[1]
FIXTURES = TESTS / "fixtures"
CATALOG = TESTS / "support" / "catalog.sql"
NOT_QUERIES = frozenset({"db"})
_DIRECTIVE = re.compile(r"--\s*([a-z_]+):\s?(.*)$")
# the directives a query may write more than once (README.md): a witness run each, an
# outcome no run can show each
REPEATED = frozenset({"witness", "witness_params", "unwitnessable"})

# the functions group: user operators and user casts of fixtures/db/schema.sql
OPERATOR_SCHEMAS = frozenset({"ext_ops", "ext_shadow", "user_eq"})
USER_CAST_TARGETS = frozenset({("ext", "pair")})


@dataclass(frozen=True)
class Query:
    file: str  # under fixtures/, without .sql
    sql: SQL
    meta: dict[str, str]
    path: tuple[str, ...]
    transformed: TransformedSQL | None
    rewrite_error: str | None = None

    @property
    def id(self) -> str:
        return f"{self.file}::{self.sql.name}"

    @property
    def name(self) -> str:
        return self.sql.name

    @property
    def text(self) -> str:
        assert self.transformed is not None, f"{self.id}: {self.rewrite_error}"
        return self.transformed.text

    @property
    def requires(self) -> set[str]:
        return set(self.meta.get("requires", "").replace(",", " ").split())

    @property
    def refused(self) -> str | None:
        return self.meta.get("refused")

    @property
    def given(self) -> list[str] | None:
        """`-- params:` in the order of the rewritten $n (sqlforge numbers by first use)"""
        values = self.meta.get("params")
        if values is None or self.transformed is None:
            return None
        return self._numbered(values)

    @property
    def witnesses(self) -> list[tuple[str, list[str]]]:
        """each `-- witness:` run (README.md): its statements, none for the parameters
        alone, and its parameters in the order of the rewritten $n: the
        `-- witness_params:` line of its rank, or the only one, else `-- params:`, else
        NULL each"""
        lines = self.meta.get("witness")
        if lines is None:
            return []
        params = self.meta.get("witness_params")
        ranked = params.split("\n") if params is not None else []
        out = []
        for i, statements in enumerate(lines.split("\n")):
            values = ranked[i] if len(ranked) > 1 else next(iter(ranked), None)
            values = values or self.meta.get("params")
            if values is not None:
                out.append((statements, self._numbered(values)))
            else:
                count = len(self.transformed.params if self.transformed else ())
                out.append((statements, ["NULL"] * count))
        return out

    @property
    def unwitnessable(self) -> list[str]:
        """the outcomes no run of the suite can show, as the report writes them
        ('column 2: ⊤ without a NULL'): a concurrent transaction, another setting"""
        lines = self.meta.get("unwitnessable")
        return lines.split("\n") if lines is not None else []

    def _numbered(self, values: str) -> list[str]:
        """'1, 'a'' (the values of :p1, :p2..., or of parameters named otherwise in the
        order of their first use) in the order of the rewritten $n; a comma between
        quotes is the value's own"""
        assert self.transformed is not None
        split = [v.strip() for v in re.findall(r"(?:'(?:[^']|'')*'|[^,'])+", values)]
        numbers = self.transformed.params
        names = sorted(numbers, key=numbers.__getitem__)
        if not all(re.fullmatch(r"p\d+", name) for name in names):
            return split
        by_name = {f"p{k}": v for k, v in enumerate(split, 1)}
        return [by_name[name] for name in names]

    @property
    def functions(self) -> bool:
        if OPERATOR_SCHEMAS & set(self.path):
            return True
        return self.transformed is not None and _calls_or_user_casts(self.text)


@dataclass
class Corpus:
    queries: tuple[Query, ...]
    refused_files: dict[str, str] = field(default_factory=dict)


def read(path: Path) -> list[Query]:
    file = path.relative_to(FIXTURES).with_suffix("").as_posix()
    loaded = load_sql(Config(sources=[path], out=TESTS))
    head = _directives(loaded[0])[0] if loaded else {}
    search = tuple(
        s.strip() for s in head.get("search_path", "").split(",") if s.strip()
    )
    out = []
    for sql in loaded:
        try:
            transformed, error = sql.transform(), None
        except DriverError as e:
            transformed, error = None, str(e)
        meta = _directives(sql)[1]
        out.append(Query(file, sql, meta, search, transformed, error))
    return out


@cache
def corpus() -> Corpus:
    queries: list[Query] = []
    refused: dict[str, str] = {}
    for folder in sorted(p for p in FIXTURES.iterdir() if p.is_dir()):
        if folder.name in NOT_QUERIES:
            continue
        for path in sorted(folder.rglob("*.sql")):
            try:
                queries.extend(read(path))
            except LoaderError as e:
                refused[path.relative_to(FIXTURES).as_posix()] = str(e)
    ids = [q.id for q in queries]
    dupes = {i for i in ids if ids.count(i) > 1}
    assert not dupes, f"duplicate query ids: {sorted(dupes)}"
    return Corpus(tuple(queries), refused)


def specific(name: str) -> list[Query]:
    """the queries of specific/<name>.sql"""
    return [q for q in corpus().queries if q.file == f"specific/{name}"]


@cache
def statements(path: Path) -> dict[str, str]:
    """name -> rewritten statement, for the harness's and the fuzzer's catalog reads"""
    loaded = load_sql(Config(sources=[path], out=TESTS))
    return {sql.name: sql.transform().text for sql in loaded}


def skip_unless(query: Query, features: set[str]) -> None:
    if missing := query.requires - features:
        pytest.skip(f"needs {', '.join(sorted(missing))}")


def _directives(sql: SQL) -> tuple[dict[str, str], dict[str, str]]:
    """(the file's directives, the query's): before and after its name line; a
    `-- witness:` and a `-- witness_params:` may repeat, their lines joined by a line
    break"""
    head: dict[str, str] = {}
    own: dict[str, str] = {}
    named = False
    for line in sql.statement[: sql.tokens[0].start].splitlines():
        text = line.strip()
        if text.startswith("--") and META_PATTERN.fullmatch(text[2:].strip()):
            named = True
        elif m := _DIRECTIVE.match(text):
            found = own if named else head
            value = m[2].strip()
            if m[1] in REPEATED and m[1] in found:
                value = f"{found[m[1]]}\n{value}"
            found[m[1]] = value
    return head, own


@cache
def _calls_or_user_casts(sql: str) -> bool:
    try:
        stack: list[object] = list(parse_sql(sql))
    except ParseError:
        return False
    while stack:
        n = stack.pop()
        if isinstance(n, tuple):
            stack.extend(n)
        elif isinstance(n, ast.Node):
            match n:
                case ast.FuncCall():
                    return True
                case ast.TypeName(names=tuple() as names) if (
                    tuple(getattr(s, "sval", None) for s in names) in USER_CAST_TARGETS
                ):
                    return True
            stack.extend(getattr(n, f) for f in n)
    return False
