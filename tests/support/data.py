"""Random data sets for the test database, drawn from its catalog."""

from __future__ import annotations

import random
from dataclasses import dataclass

import asyncpg

from .corpus import CATALOG, statements
from .db import Db

# their rows break a NOT VALID constraint: kept as loaded
FIXED = {("fz", "nv"), ("public", "legacy")}

POOLS = {
    "integer": ["0", "1", "2", "3", "-1"],
    "smallint": ["0", "1", "2", "3"],
    "bigint": ["0", "1", "2", "3", "-1"],
    "numeric": ["0", "1.5", "2", "-2.25", "10", "'NaN'", "'Infinity'", "'-Infinity'"],
    "double precision": ["0", "1.5", "-2", "'NaN'", "'Infinity'", "'-Infinity'"],
    "real": ["0", "1.5", "-2", "'NaN'", "'Infinity'", "'-Infinity'"],
    "text": ["''", "'a'", "'b'", "'x y'", "'a@x'", "'A'"],
    "character varying": ["''", "'a'", "'b@y'"],
    "character": ["'fr'", "'us'"],
    "boolean": ["true", "false"],
    "date": [
        "'2024-01-01'",
        "'1999-12-31'",
        "'2026-06-30'",
        "'infinity'",
        "'-infinity'",
    ],
    "timestamp without time zone": [
        "'2024-01-01 10:00'",
        "'2026-06-30 23:59:59'",
        "'infinity'",
        "'-infinity'",
    ],
    "timestamp with time zone": [
        "'2024-01-01 10:00+00'",
        "'2026-06-30 23:59:59+02'",
        "'infinity'",
        "'-infinity'",
    ],
    "interval": ["'0'", "'1 day'", "'-2 hours'"],
    "jsonb": [
        "'{}'",
        '\'{"lang": "en"}\'',
        "'{\"lang\": null}'",
        '\'{"n": "5", "draft": true}\'',
        '\'{"a": {"b": "x"}}\'',
        "'[]'",
        "'[1]'",
        "'[null, \"x\"]'",
        "'null'",
        "'1'",
        "'\"s\"'",
    ],
    "uuid": [
        "'00000000-0000-0000-0000-000000000001'",
        "'00000000-0000-0000-0000-000000000002'",
    ],
    "bytea": ["'\\x'", "'\\x00ff'"],
    "inet": ["'127.0.0.1'", "'10.0.0.1'"],
}
POOLS["json"] = POOLS["jsonb"]
RANGES = ["'empty'", "'[1,3)'", "'(,5]'", "'[2,2]'"]


@dataclass
class Type:
    oid: int
    name: str
    kind: str  # b base, c composite, d domain, e enum, r range, A array
    base: int = 0  # a domain's base type, an array's element type
    fields: tuple[tuple[str, int], ...] = ()
    labels: tuple[str, ...] = ()


@dataclass
class Column:
    name: str
    type: int
    notnull: bool
    always: bool  # GENERATED ALWAYS AS IDENTITY
    ref: tuple[str, str, str] | None  # a foreign key's (schema, table, column)


@dataclass
class Table:
    schema: str
    name: str
    columns: list[Column]

    @property
    def qname(self) -> str:
        return f'"{self.schema}"."{self.name}"'


def catalog(db: Db, schemas: list[str]) -> tuple[list[Table], dict[int, Type]]:
    rows = db.fetch(statements(CATALOG)["tables"], schemas)
    tables: dict[tuple[str, str], Table] = {}
    for r in rows:
        t = tables.setdefault((r[0], r[1]), Table(r[0], r[1], []))
        ref = (r[6][0], r[6][1], r[6][2]) if r[6] else None
        t.columns.append(Column(r[2], r[3], r[4], r[5], ref))
    oids = {c.type for t in tables.values() for c in t.columns}
    return _ordered(tables), _types(db, oids)


def _ordered(tables: dict[tuple[str, str], Table]) -> list[Table]:
    out: list[Table] = []
    done: set[tuple[str, str]] = set()

    def visit(key: tuple[str, str], seen: tuple[tuple[str, str], ...] = ()) -> None:
        if key in done or key in seen:
            return
        for c in tables[key].columns:
            if c.ref and (c.ref[0], c.ref[1]) in tables:
                visit((c.ref[0], c.ref[1]), (*seen, key))
        done.add(key)
        out.append(tables[key])

    for key in tables:
        visit(key)
    return out


def _types(db: Db, oids: set[int]) -> dict[int, Type]:
    out: dict[int, Type] = {}
    todo = set(oids)
    read = statements(CATALOG)["types"]
    while todo:
        todo_now, todo = todo, set()
        for oid, name, kind, base, fields, labels in db.fetch(read, list(todo_now)):
            pairs = tuple(
                (f.rsplit(":", 1)[0], int(f.rsplit(":", 1)[1])) for f in fields or []
            )
            out[oid] = Type(oid, name, kind, base, pairs, tuple(labels or []))
            todo |= ({base} if base else set()) | {f[1] for f in pairs}
        todo -= set(out)
    return out


class Generator:
    def __init__(
        self, types: dict[int, Type], rng: random.Random, p_null: float
    ) -> None:
        self.types, self.rng, self.p_null = types, rng, p_null

    def value(self, oid: int, nullable: bool = True, depth: int = 0) -> str:
        if nullable and self.rng.random() < self.p_null:
            return "NULL"
        t = self.types[oid]
        match t.kind:
            case "d":
                return f"{self.value(t.base, False, depth)}::{t.name}"
            case "e":
                return f"'{self.rng.choice(t.labels)}'::{t.name}"
            case "r":
                return f"{self.rng.choice(RANGES)}::{t.name}"
            case "c":
                fields = [
                    self.value(f[1], True, depth + 1) if depth < 3 else "NULL"
                    for f in t.fields
                ]
                return (
                    f"ROW({', '.join(fields)})::{t.name}"
                    if fields
                    else f"ROW()::{t.name}"
                )
            case "A":
                size = self.rng.choice([0, 1, 1, 2, 3])
                elems = [self.value(t.base, True, depth + 1) for _ in range(size)]
                return f"ARRAY[{', '.join(elems)}]::{t.name}"
            case _:
                return self.rng.choice(POOLS.get(t.name, ["NULL"])) + f"::{t.name}"


def clear(db: Db, tables: list[Table]) -> None:
    """the empty data set: every table emptied, but the FIXED ones"""
    names = ", ".join(t.qname for t in tables if (t.schema, t.name) not in FIXED)
    truncate = f"TRUNCATE {names} RESTART IDENTITY CASCADE"
    # on a --dsn server, autovacuum's ANALYZE of a table may deadlock with it: run it again
    for attempt in range(3):
        try:
            db.execute(truncate)
            break
        except asyncpg.DeadlockDetectedError:
            if attempt == 2:
                raise


def load(
    db: Db, tables: list[Table], types: dict[int, Type], seed: int
) -> dict[str, int]:
    p_null = random.Random(seed).choice([0.1, 0.3, 0.6])
    clear(db, tables)
    keys: dict[tuple[str, str, str], list[str]] = {}
    counts = {}
    for t in tables:
        if (t.schema, t.name) in FIXED:
            continue
        gen = Generator(types, random.Random(f"{seed}:{t.qname}"), p_null)
        counts[f"{t.schema}.{t.name}"] = 0
        for _ in range(gen.rng.choice([0, 1, 2, 3, 4, 6])):
            for _attempt in range(3):
                drawn = [_draw(gen, c, keys) for c in t.columns]
                row = [v for v in drawn if v is not None]
                if len(row) < len(drawn):  # a NOT NULL foreign key with no parent row
                    break
                over = (
                    " OVERRIDING SYSTEM VALUE"
                    if any(c.always for c in t.columns)
                    else ""
                )
                cols = ", ".join(f'"{c.name}"' for c in t.columns)
                try:
                    db.execute(
                        f"INSERT INTO {t.qname} ({cols}){over} VALUES ({', '.join(row)})"
                    )
                except Exception:  # noqa: BLE001, S112 - a CHECK, a duplicate key...: draw again
                    continue
                for c, v in zip(t.columns, row):
                    keys.setdefault((t.schema, t.name, c.name), []).append(v)
                counts[f"{t.schema}.{t.name}"] += 1
                break
    return counts


def _draw(
    gen: Generator, c: Column, keys: dict[tuple[str, str, str], list[str]]
) -> str | None:
    if c.ref is None:
        return gen.value(c.type, not c.notnull)
    parents = [v for v in keys.get(c.ref, []) if v != "NULL"]
    if not c.notnull and (not parents or gen.rng.random() < gen.p_null):
        return "NULL"
    return gen.rng.choice(parents) if parents else None
