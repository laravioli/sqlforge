"""Rewritten statements through PostgreSQL's prepare (the Fetcher) and the Engine."""

from __future__ import annotations

import asyncio
from dataclasses import dataclass, field, replace
from pathlib import Path
from urllib.parse import quote

import asyncpg
from pglast.parser import scan

from sqlforge.inference.engine import Engine
from sqlforge.inference.structures.result import Analysis
from sqlforge.introspection.fetch import Fetcher
from sqlforge.introspection.structures import PreparedSQL
from sqlforge.structures import SQL, Origin, QueryKind, TransformedSQL
from sqlforge.tree import TreeError, decode
from sqlforge.tree.nodefuncs import expr_type, walk
from sqlforge.tree.nodes import Node, RangeTblEntry, SetOperationStmt

from .claims import Claim, of
from .corpus import CATALOG, statements

FUZZER = Path("fuzzer")


def tree_types(tree: Node) -> set[int]:
    """every type a tree names: each expression's, a set operation's and VALUES' columns'"""
    out: set[int] = set()
    for node in walk(tree):
        match node:
            case (
                SetOperationStmt(colTypes=tuple() as oids)
                | RangeTblEntry(coltypes=tuple() as oids)
            ):
                out.update(oids)
            case _:
                if (oid := expr_type(node)) is not None:
                    out.add(oid)
    return out


def named_types(p: PreparedSQL) -> set[int]:
    """the types a prepared statement names: its parameters', its results', its tree's"""
    try:
        tree = set() if p.tree is None else tree_types(decode(p.tree))
    except TreeError:  # the engine reports it
        tree = set()
    return set(p.param_oids) | {r.oid for r in p.results} | tree


@dataclass
class Run:
    pg_error: str | None = None
    analysis: Analysis | None = None
    claims: list[Claim] = field(default_factory=list)
    params: list[str] = field(default_factory=list)
    arrays: list[bool] = field(default_factory=list)
    # the types the statement names (its tree's too) that the Fetcher didn't fetch
    unfetched: frozenset[int] = frozenset()

    @property
    def status(self) -> str:
        """pg-error, crash, bypassed, unsupported or ok"""
        if self.pg_error is not None:
            return "pg-error"
        a = self.analysis
        assert a is not None
        if a.internal:
            return "crash"
        return "bypassed" if a.bypassed else "unsupported" if a.error else "ok"

    @property
    def error(self) -> str:
        return self.pg_error or (self.analysis and self.analysis.error) or ""


def generated(name: str, text: str) -> TransformedSQL:
    """a fuzzer's statement, rewritten by sqlforge; its kind comes from its prepare"""
    origin = Origin(FUZZER, FUZZER / f"{name}.sql", 0)
    return SQL(name, origin, QueryKind.MANY, text, tuple(scan(text))).transform()


def dsn_with(dsn: str, path: tuple[str, ...]) -> str:
    if not path:
        return dsn
    option = quote("-c search_path=" + ",".join(path))
    return f"{dsn}{'&' if '?' in dsn else '?'}options={option}"


def analyze(
    dsn: str, todo: dict[str, TransformedSQL], path: tuple[str, ...]
) -> dict[str, Run]:
    return asyncio.run(_analyze(dsn, todo, path))


async def _analyze(
    dsn: str, todo: dict[str, TransformedSQL], path: tuple[str, ...]
) -> dict[str, Run]:
    runs: dict[str, Run] = {}
    kept: list[TransformedSQL] = []
    type_name = statements(CATALOG)["type_name"]
    conn = await asyncpg.connect(dsn_with(dsn, path), server_settings={"jit": "off"})
    # the Fetcher stops at the first statement PostgreSQL rejects: find those first
    try:
        for sid, sql in todo.items():
            try:
                stmt = await conn.prepare(sql.text)
            except asyncpg.PostgresError as e:
                runs[sid] = Run(pg_error=str(e).splitlines()[0])
                continue
            types = [
                await conn.fetchval(type_name, p.oid) for p in stmt.get_parameters()
            ]
            attrs = stmt.get_attributes()
            runs[sid] = Run(
                params=types, arrays=[a.type.kind == "array" for a in attrs]
            )
            # the Fetcher's records are found by name: the id is unique
            kind = sql.kind if sql.origin.src != FUZZER else _kind(bool(attrs))
            kept.append(replace(sql, name=sid, kind=kind))
    finally:
        await conn.close()
    fetched = await Fetcher.fetch(dsn_with(dsn, path), kept)
    engine = Engine(fetched.types, fetched.operators)
    for p in fetched.prepared:
        analysis = engine.analyze_one(p)
        runs[p.name].analysis = analysis
        runs[p.name].unfetched = frozenset(named_types(p) - fetched.types.keys())
        runs[p.name].claims = [of(c, fetched.types) for c in analysis.columns]
    return runs


def _kind(returns_rows: bool) -> QueryKind:
    return QueryKind.MANY if returns_rows else QueryKind.EXEC
