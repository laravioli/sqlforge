"""Specific: introspection's catalog statements (specific/introspection_stmt.sql)."""

from __future__ import annotations

import json

import pytest
from support.corpus import CATALOG, specific, statements
from support.db import Db
from support.suite import Suite

from sqlforge.introspection.stmt import (
    PREPARED_RESULT_TYPES,
    TYPE_ENUM,
    TYPES,
)

SQL = {q.name: q.text for q in specific("introspection_stmt")}
HARNESS = statements(CATALOG)


@pytest.fixture(scope="module")
def db(suite: Suite) -> Db:
    return suite.db


@pytest.fixture(scope="module")
def types(db: Db) -> dict[int, dict]:
    return {r["oid"]: dict(r) for r in db.fetch(TYPES)}


def oid(db: Db, regtype: str) -> int:
    return db.fetchval(SQL["type_oid"], regtype)


def test_types_every_type(db: Db, types: dict[int, dict]) -> None:
    """every type of the database, the user's among them, arrays and pg_catalog's too"""
    every = {r["oid"] for r in db.fetch(SQL["all_type_oids"])}
    print(f"\nTYPES: {len(types)} types")
    assert set(types) == every
    want = [
        "intro.pos", "intro.small_pos", "intro.tiny_pos", "intro.ints", "intro.pos_list",
        "intro.pair", "intro.dpair", "intro.ddpair", "intro.floatrange",
        "intro.floatmultirange", "intro.drange", "intro.mood", "intro.blank", "intro.t",
        "intro.v", "intro.mv", "intro.pair[]", "integer[]",
    ]  # fmt: skip
    assert {oid(db, w) for w in want} <= set(types), "a type is missing"


def test_lookup_types_each_oid_once(db: Db, types: dict[int, dict]) -> None:
    rows = db.fetch(TYPES)
    print(f"\nTYPES: {len(rows)} rows")
    assert len(rows) == len({r["oid"] for r in rows}), "a type comes back twice"
    assert set(types) <= {r["oid"] for r in rows}, "an asked type is missing"


@pytest.mark.parametrize(
    "domain,base",
    [
        ("intro.pos", "integer"),
        ("intro.small_pos", "integer"),
        ("intro.tiny_pos", "integer"),
        ("intro.ints", "integer[]"),
        ("intro.pos_list", "intro.pos[]"),
        ("intro.dpair", "intro.pair"),
        ("intro.ddpair", "intro.pair"),
        ("intro.drange", "intro.floatrange"),
    ],
)
def test_lookup_types_domain_base(
    db: Db, types: dict[int, dict], domain: str, base: str
) -> None:
    row = types[oid(db, domain)]
    assert row["kind"] == b"d"
    assert row["basetype"] == oid(db, base), (
        f"basetype {row['basetype_name']}, not {base}"
    )
    assert row["basetype"] in types, "the base type itself is not returned"


def test_lookup_types_array_of_domain(db: Db, types: dict[int, dict]) -> None:
    arr = types[oid(db, "intro.pos[]")]
    assert arr["category"] == "A" and arr["elemtype"] == oid(db, "intro.pos")


@pytest.mark.parametrize(
    "name,kind,subtype",
    [
        ("intro.floatrange", b"r", "double precision"),
        ("intro.floatmultirange", b"m", "double precision"),
        ("int4multirange", b"m", "integer"),
    ],
)
def test_lookup_types_ranges(
    db: Db, types: dict[int, dict], name: str, kind: bytes, subtype: str
) -> None:
    row = types[oid(db, name)]
    assert row["kind"] == kind and row["range_subtype"] == oid(db, subtype)


def test_lookup_types_table(db: Db, types: dict[int, dict]) -> None:
    row = types[oid(db, "intro.t")]
    attrs = json.loads(row["attributes"])
    assert row["comp_kind"] == b"r"
    names = [a["name"] for a in attrs]
    assert names == ["id", "p", "ps", "d", "fr", "fm", "im", "m", "nn", "ar"], (
        "dropped column?"
    )
    nullable = {a["name"]: a["nullable"] for a in attrs}
    assert not nullable["id"] and not nullable["nn"]
    assert all(nullable[c] for c in ("p", "ps", "d", "fr", "fm", "im", "m", "ar"))


@pytest.mark.parametrize("view,kind", [("intro.v", b"v"), ("intro.mv", b"m")])
def test_lookup_types_views(
    db: Db, types: dict[int, dict], view: str, kind: bytes
) -> None:
    row = types[oid(db, view)]
    assert row["comp_kind"] == kind
    assert all(a["nullable"] for a in json.loads(row["attributes"]))


@pytest.mark.parametrize("relation", ["intro.t", "intro.v", "intro.mv", "intro.pair"])
def test_lookup_types_relid(db: Db, types: dict[int, dict], relation: str) -> None:
    """a relation's row type carries the relation's own OID, by which the tree names it"""
    row = types[db.fetchval(SQL["row_type"], relation)]
    assert row["relid"] == db.fetchval(HARNESS["relation_oid"], relation)


def test_lookup_types_relid_none(db: Db, types: dict[int, dict]) -> None:
    assert types[oid(db, "intro.mood")]["relid"] is None


def test_lookup_types_sequence(db: Db, types: dict[int, dict]) -> None:
    seq = db.fetchval(SQL["row_type"], "intro.seq")
    print(f"\nintro.seq: reltype {seq}, {'in' if seq in types else 'not in'} TYPES")
    if seq:
        assert seq in types and types[seq]["comp_kind"] == b"S"


@pytest.mark.parametrize(
    "table,column,nullable",
    [
        ("fz.nv", "a", True),  # NOT NULL added NOT VALID over a stored NULL
        ("fz.nv", "b", False),
        ("fz.par", "a", True),  # NOT NULL NO INHERIT; the child holds a NULL
        ("fz.chi", "a", True),
        ("fz.par", "b", False),
        ("public.legacy", "code", True),
    ],
)
def test_lookup_types_not_null_pg18(
    db: Db,
    suite: Suite,
    types: dict[int, dict],
    table: str,
    column: str,
    nullable: bool,
) -> None:
    suite.require({"pg18"})
    row = types[db.fetchval(SQL["row_type"], table)]
    attrs = {a["name"]: a for a in json.loads(row["attributes"])}
    assert attrs[column]["nullable"] is nullable


def test_type_enum(db: Db) -> None:
    enums = {r["oid"]: r for r in db.fetch(TYPE_ENUM)}
    print(f"\nTYPE_ENUM: {len(enums)} enums")
    assert enums[oid(db, "intro.mood")]["values"] == ["sad", "ok", "happy"], (
        "not in sort order"
    )
    # an enum without values has no row: the Fetcher reads it as []
    assert oid(db, "intro.blank") not in enums


def test_prepared_result_types(db: Db) -> None:
    stmt = db.run(db.conn.prepare(SQL["declared_result_types"]))
    row = db.fetchrow(PREPARED_RESULT_TYPES, [stmt.get_name()])
    assert row is not None
    declared = ["intro.tiny_pos", "intro.ddpair", "intro.floatmultirange", "intro.mood"]
    want = [oid(db, t) for t in (*declared, "intro.ints", "intro.small_pos")]
    print(
        f"\nprotocol types {[a.type.oid for a in stmt.get_attributes()]}, prepared result "
        f"types {row['result_types']}, declared {want}"
    )
    assert row["result_types"] == want
