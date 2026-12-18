"""PostgreSQL as the judge: what each column shows on the data sets."""

from __future__ import annotations

import random
import re
from dataclasses import dataclass, field

from pglast import ast, parse_sql
from pglast.stream import RawStream

from .claims import Claim
from .corpus import CATALOG, statements
from .db import Db

PARAMS = {
    "integer": ["1", "0", "3"],
    "bigint": ["1", "2"],
    "smallint": ["1"],
    "numeric": ["1.5", "0", "'NaN'", "'-Infinity'"],
    "double precision": ["1.5", "'Infinity'", "'NaN'"],
    "text": ["'a'", "'a@x'", "''"],
    "character varying": ["'a'"],
    "boolean": ["true", "false"],
    "date": ["'2024-01-01'", "'infinity'"],
    "jsonb": ["'{\"a\": 1}'", "'null'"],
    "json": ["'{}'"],
    "timestamp with time zone": ["'2024-01-01 10:00+00'", "'-infinity'"],
    "timestamp without time zone": ["'2024-01-01 10:00'", "'infinity'"],
    "uuid": ["'00000000-0000-0000-0000-000000000001'"],
    "interval": ["'1 day'"],
    "integer[]": ["'{1,NULL}'", "'{}'"],
    "text[]": ["'{a}'", "'{}'"],
    "bigint[]": ["'{1}'"],
    "numeric[]": ["'{1.5}'"],
}


@dataclass
class Seen:
    null: bool = False
    value: bool = False
    not_row: bool = False


@dataclass
class Observed:
    columns: list[Seen] = field(default_factory=list)
    elements: dict[int, Seen] = field(default_factory=dict)
    runs: int = 0
    errors: list[str] = field(default_factory=list)
    # a `-- witness:` that fails, or makes the query fail, witnesses nothing
    witness_errors: list[str] = field(default_factory=list)


def bind(
    sql: str, params: list[str], rng: random.Random, given: list[str] | None = None
) -> str:
    """$n replaced by a literal of its type, the same one at every occurrence"""
    drawn: dict[int, str] = {}

    def literal(m: re.Match[str]) -> str:
        i = int(m[1]) - 1
        if i not in drawn:
            t = params[i] if i < len(params) else "text"
            if given and i < len(given):
                drawn[i] = f"({given[i]}::{t})"
            else:
                v = (
                    "NULL"
                    if rng.random() < 0.25
                    else rng.choice(PARAMS.get(t, ["NULL"]))
                )
                drawn[i] = f"({v}::{t})"
        return drawn[i]

    return re.sub(r"\$(\d+)(?!\d)", literal, sql)


def _not_row(x: str, notnull: list[str]) -> str:
    if not notnull:
        return "false"
    fields = ", ".join(f'({x})."{c}"' for c in notnull)
    return f"(num_nonnulls({x}) = 1 AND num_nonnulls({fields}) < {len(notnull)})"


class NotNullColumns:
    def __init__(self, db: Db) -> None:
        rows = db.fetch(statements(CATALOG)["not_null_columns"])
        self.cols = {r[0]: list(r[1] or []) for r in rows}

    def __call__(self, stored: str | None) -> list[str]:
        return self.cols.get(stored or "", [])


_DML = (ast.InsertStmt, ast.UpdateStmt, ast.DeleteStmt, ast.MergeStmt)
# the probe's own name for the statement read: a statement's WITH query may be named q
Q = "sqlforge_probe"


type _Top = (
    ast.SelectStmt | ast.InsertStmt | ast.UpdateStmt | ast.DeleteStmt | ast.MergeStmt
)


def _top(sql: str) -> _Top | None:
    """sql's statement, of a kind that may have a WITH clause"""
    match stmt := parse_sql(sql)[0].stmt:
        case (
            ast.SelectStmt()
            | ast.InsertStmt()
            | ast.UpdateStmt()
            | ast.DeleteStmt()
            | ast.MergeStmt()
        ):
            return stmt
    return None


def modifies(sql: str) -> bool:
    """an INSERT, UPDATE, DELETE or MERGE, or a statement whose WITH query is one: PostgreSQL
    runs those at a statement's top only, never in a subquery"""
    stmt = _top(sql)
    if stmt is None:
        return False
    ctes = stmt.withClause.ctes if stmt.withClause is not None else None
    return isinstance(stmt, _DML) or any(
        isinstance(c, ast.CommonTableExpr) and isinstance(c.ctequery, _DML)
        for c in ctes or ()
    )


def probe(
    sql: str,
    claims: list[Claim],
    arrays: list[bool],
    notnull: NotNullColumns,
    dml: bool,
) -> str:
    """one query reading every column of sql once; unnest runs in the select list, where a
    NULL element of a composite array stays NULL"""
    cols = ", ".join(f"c{i}" for i in range(len(arrays)))
    parts = []
    for i, is_array in enumerate(arrays):
        c = claims[i] if i < len(claims) else Claim("⊤")
        x = f"{Q}.c{i}"
        row = f"bool_or({_not_row(x, notnull(c.stored))})" if c.stored else "false"
        parts += [
            f"bool_or(num_nonnulls({x}) = 0)",
            f"bool_or(num_nonnulls({x}) = 1)",
            row,
        ]
        if is_array:
            e = c.elem or Claim("⊤")
            inner = _not_row("z.e", notnull(e.stored)) if e.stored else "false"
            elems = f"FROM (SELECT unnest({x}) AS e) AS z"
            parts += [
                f"bool_or((SELECT bool_or(num_nonnulls(z.e) = 0) {elems}))",
                f"bool_or((SELECT bool_or(num_nonnulls(z.e) = 1) {elems}))",
                f"bool_or((SELECT bool_or({inner}) {elems}))",
            ]
    reads = f"count(*), {', '.join(parts) or 'true'}"
    # the newline ends a -- comment the query may end with, which would swallow the )
    if not dml:
        return f"SELECT {reads} FROM ({sql}\n) AS {Q}({cols})"
    # its RETURNING rows, in the probe's own WITH, its WITH queries before it (the caller
    # runs it in a transaction rolled back)
    stmt, ctes = _top(sql), ""
    if stmt is not None and (w := stmt.withClause) is not None:
        # pglast writes the list without WITH, with RECURSIVE when it is
        ctes = f"{RawStream()(w)}, "
        stmt.withClause = None
        sql = RawStream()(stmt)
    return f"WITH {ctes}{Q}({cols}) AS ({sql}\n) SELECT {reads} FROM {Q}"


def observe(
    db: Db,
    sql: str,
    claims: list[Claim],
    arrays: list[bool],
    notnull: NotNullColumns,
    obs: Observed,
    dml: bool = False,
) -> str | None:
    """sql's columns on the data loaded, added to obs; PostgreSQL's error if it fails"""
    if not obs.columns:
        obs.columns = [Seen() for _ in arrays]
        obs.elements = {i: Seen() for i, a in enumerate(arrays) if a}
    try:
        row = db.fetchrow(probe(sql, claims, arrays, notnull, dml))
    except Exception as e:  # noqa: BLE001 - fails on this data: nothing to learn
        obs.errors.append(str(e).splitlines()[0])
        return obs.errors[-1]
    assert row is not None
    obs.runs += 1
    flags, k = list(row)[1:], 0
    for i, is_array in enumerate(arrays):
        s = obs.columns[i]
        s.null |= bool(flags[k])
        s.value |= bool(flags[k + 1])
        s.not_row |= bool(flags[k + 2])
        k += 3
        if is_array:
            e = obs.elements[i]
            e.null |= bool(flags[k])
            e.value |= bool(flags[k + 1])
            e.not_row |= bool(flags[k + 2])
            k += 3
    return None


def contradictions(claims: list[Claim], obs: Observed) -> list[str]:
    out = []
    for i, c in enumerate(claims):
        if i >= len(obs.columns):
            break
        out += [f"column {i + 1}: {m}" for m in _check(c, obs.columns[i])]
        if c.elem is not None and i in obs.elements:
            out += [
                f"column {i + 1} elements: {m}" for m in _check(c.elem, obs.elements[i])
            ]
    return out


def _check(c: Claim, s: Seen) -> list[str]:
    out = []
    if c.null in ("NN", "⊥") and s.null:
        out.append(f"claimed {c.null}, PostgreSQL returned NULL")
    if c.null in ("NUL", "⊥") and s.value:
        out.append(f"claimed {c.null}, PostgreSQL returned a value")
    if c.stored and s.not_row:
        out.append(
            f"claimed rows of {c.stored}, PostgreSQL returned a value with a NOT NULL "
            "column NULL"
        )
    return out


def refutes(claims: list[Claim], obs: Observed | None) -> str:
    """what the runs say of claims sharper than their expectation: one that shows what
    they exclude proves them wrong; none, and the expectation may allow too much"""
    if obs is None or not obs.runs:
        return "no run of test_expect.py to tell"
    if refuted := contradictions(claims, obs):
        return "; ".join(refuted) + ": the engine is wrong"
    return "no run shows what the engine excludes: the expectation may be too loose"


def unwitnessed(claims: list[Claim], obs: Observed) -> list[str]:
    """the outcomes the claims allow that no run showed, 'column 2: ⊤ without a NULL'
    (README.md, "How the expectations are written")"""
    out = []
    for i, c in enumerate(claims):
        s = obs.columns[i] if i < len(obs.columns) else Seen()
        out += [f"column {i + 1}: {m}" for m in _unshown(c, s)]
        if c.elem is not None:
            e = obs.elements.get(i, Seen())
            out += [f"column {i + 1}: elements {m}" for m in _unshown(c.elem, e)]
    return out


def _unshown(c: Claim, s: Seen) -> list[str]:
    """⊤ allows a NULL and a value, NN and NUL a row (else ⊥ is sharper), ⊥ nothing"""
    match c.null:
        case "⊤":
            outcomes = (("NULL", s.null), ("value", s.value))
            return [f"⊤ without a {what}" for what, shown in outcomes if not shown]
        case "NN" if not s.value:
            return ["NN without a row"]
        case "NUL" if not s.null:
            return ["NUL without a row"]
    return []
