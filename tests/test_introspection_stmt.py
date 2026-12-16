"""Specific: introspection's catalog statements (specific/introspection_stmt.sql)."""

from __future__ import annotations

import json

import pytest
from support.corpus import CATALOG, specific, statements
from support.db import Db
from support.suite import Suite

from sqlforge.introspection.stmt import (
    LOOKUP_TYPES,
    PREPARED_RESULT_TYPES,
    TYPE_ENUM,
    USER_TYPE_OIDS,
)

SQL = {q.name: q.text for q in specific("introspection_stmt")}
HARNESS = statements(CATALOG)


@pytest.fixture(scope="module")
def db(suite: Suite) -> Db:
    return suite.db


@pytest.fixture(scope="module")
def types(db: Db) -> dict[int, dict]:
    oids = db.fetchval(USER_TYPE_OIDS)
    return {r["oid"]: dict(r) for r in db.fetch(LOOKUP_TYPES, oids)}


def oid(db: Db, regtype: str) -> int:
    return db.fetchval(SQL["type_oid"], regtype)


def test_user_type_oids(db: Db) -> None:
    oids = set(db.fetchval(USER_TYPE_OIDS))
    rows = db.fetch(SQL["types_by_oid"], list(oids))
    kinds: dict[str, int] = {}
    for r in rows:
        kinds[r["typtype"]] = kinds.get(r["typtype"], 0) + 1
    schemas = sorted({r["nspname"] for r in rows})
    print(
        f"\nUSER_TYPE_OIDS: {len(oids)} types, by kind {dict(sorted(kinds.items()))}, "
        f"schemas {schemas}"
    )
    want = [
        "intro.pos", "intro.small_pos", "intro.tiny_pos", "intro.ints", "intro.pos_list",
        "intro.pair", "intro.dpair", "intro.ddpair", "intro.floatrange",
        "intro.floatmultirange", "intro.drange", "intro.mood", "intro.blank", "intro.t",
        "intro.v", "intro.mv",
    ]  # fmt: skip
    assert {oid(db, w) for w in want} <= oids, "a user type is missing"
    # array types come through their element
    assert oid(db, "intro.pair[]") not in oids
    assert {r["nspname"] for r in rows}.isdisjoint({"pg_catalog", "information_schema"})


def test_lookup_types_each_oid_once(db: Db, types: dict[int, dict]) -> None:
    oids = db.fetchval(USER_TYPE_OIDS)
    rows = db.fetch(LOOKUP_TYPES, oids)
    print(
        f"\nLOOKUP_TYPES on the user types: {len(rows)} rows ({len(oids)} asked, the rest "
        "reached through elements, attributes, subtypes, bases)"
    )
    assert len(rows) == len({r["oid"] for r in rows}), "a type comes back twice"
    assert set(oids) <= {r["oid"] for r in rows}, "an asked type is missing"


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
    print(
        f"\nintro.seq: reltype {seq}, {'in' if seq in types else 'not in'} LOOKUP_TYPES"
    )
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
