"""Specific: the btree comparisons the Fetcher fetches (BTREE_COMPARISONS), each read in
one btree family, and the Catalog's btree comparisons, on schema intro_cmp."""

from __future__ import annotations

import asyncio

import pytest
from support.suite import Suite

from sqlforge.inference.catalog import Catalog
from sqlforge.introspection.fetch import Fetcher
from sqlforge.introspection.structures import BtreeCmpOp, Oid, PGData
from sqlforge.tree.enums import CompareType

LT, LE, EQ, GE, GT, NE = (
    CompareType.COMPARE_LT,
    CompareType.COMPARE_LE,
    CompareType.COMPARE_EQ,
    CompareType.COMPARE_GE,
    CompareType.COMPARE_GT,
    CompareType.COMPARE_NE,
)

# the operators a btree family holds, and those no family holds whose negator is a
# family's =, read as its <>
BTREE_OPERATORS = """
SELECT a.amopopr FROM pg_amop a JOIN pg_am m ON m.oid = a.amopmethod
WHERE m.amname = 'btree'
UNION
SELECT o.oid FROM pg_operator o
JOIN pg_amop a ON a.amopopr = o.oprnegate AND a.amopstrategy = 3
JOIN pg_am m ON m.oid = a.amopmethod AND m.amname = 'btree'
WHERE NOT EXISTS (
    SELECT FROM pg_amop b WHERE b.amopopr = o.oid AND b.amopmethod = m.oid)
"""


@pytest.fixture(scope="module")
def data(suite: Suite) -> PGData:
    return asyncio.run(Fetcher.fetch(suite.dsn, []))


@pytest.fixture(scope="module")
def fetched(data: PGData) -> dict[Oid, BtreeCmpOp]:
    return {c.opno: c for c in data.btree_cmps}


@pytest.fixture(scope="module")
def catalog(data: PGData) -> Catalog:
    return Catalog(data)


def op(suite: Suite, signature: str) -> int:
    return suite.db.fetchval("SELECT $1::text::regoperator::oid", signature)


def family(suite: Suite, name: str) -> int:
    return suite.db.fetchval(
        "SELECT f.oid FROM pg_opfamily f JOIN pg_am m ON m.oid = f.opfmethod"
        " WHERE m.amname = 'btree' AND f.opfname = $1",
        name,
    )


def test_every_btree_operator(suite: Suite, fetched: dict[Oid, BtreeCmpOp]) -> None:
    """every operator a btree family holds, and every <> read through its negator, once;
    no other operator"""
    operators = suite.db.fetch(BTREE_OPERATORS)
    assert set(fetched) == {r[0] for r in operators}
    assert len(fetched) == len(operators)


def test_every_btree_member(suite: Suite, fetched: dict[Oid, BtreeCmpOp]) -> None:
    """each operator a btree family holds is read in one of its families, with its
    strategy there"""
    members: dict[int, dict[int, int]] = {}
    for opno, fam, strategy in suite.db.fetch(
        "SELECT a.amopopr, a.amopfamily, a.amopstrategy FROM pg_amop a"
        " JOIN pg_am m ON m.oid = a.amopmethod WHERE m.amname = 'btree'"
    ):
        members.setdefault(opno, {})[fam] = strategy
    for opno, families in members.items():
        o = fetched[opno]
        assert o.opfamily in families, opno
        assert o.cmptype == families[o.opfamily], opno


def test_smallest_family(suite: Suite, fetched: dict[Oid, BtreeCmpOp]) -> None:
    """an operator in several btree families is read in the one of smallest OID,
    PostgreSQL's own tie-break (get_ordering_op_properties)"""
    rows = suite.db.fetch(
        "SELECT a.amopopr, min(a.amopfamily) FROM pg_amop a"
        " JOIN pg_am m ON m.oid = a.amopmethod WHERE m.amname = 'btree'"
        " GROUP BY a.amopopr HAVING count(*) > 1"
    )
    assert rows
    for opno, smallest in rows:
        assert fetched[opno].opfamily == smallest, opno


def test_types_are_the_operators(suite: Suite) -> None:
    """every btree member's two types are its operator's own, in each of its families:
    an operator's types found in one family serve the others"""
    differ = suite.db.fetchval(
        "SELECT count(*) FROM pg_amop a JOIN pg_am m ON m.oid = a.amopmethod"
        " JOIN pg_operator o ON o.oid = a.amopopr WHERE m.amname = 'btree'"
        " AND (a.amoplefttype <> o.oprleft OR a.amoprighttype <> o.oprright)"
    )
    assert differ == 0


@pytest.mark.parametrize(
    "signature,family_name,cmptype",
    [
        ("=(int4,int4)", "integer_ops", EQ),
        ("<(int4,int8)", "integer_ops", LT),
        (">=(int8,int2)", "integer_ops", GE),
        ("<>(int4,int4)", "integer_ops", NE),
        ("<=(text,text)", "text_ops", LE),
        ("=(text,text)", "text_ops", EQ),
        ("<>(text,text)", "text_ops", NE),
        ("~<~(text,text)", "text_pattern_ops", LT),
        (">(date,timestamptz)", "datetime_ops", GT),
        ("=(anyarray,anyarray)", "array_ops", EQ),
        ("=(record,record)", "record_ops", EQ),
        ("*=(record,record)", "record_image_ops", EQ),
        ("intro_cmp.<<<(int4,int4)", "mine_ops", LT),
        ("intro_cmp.===(int4,int4)", "mine_ops", EQ),
        ("intro_cmp.>>>(int4,int4)", "mine_ops", GT),
        ("intro_cmp.!==(int4,int4)", "mine_ops", NE),
        ("intro_cmp.<(intro_cmp.pt,intro_cmp.pt)", "first_ops", LT),
        ("intro_cmp.=(intro_cmp.pt,intro_cmp.pt)", "first_ops", EQ),
    ],
)
def test_comparison(
    suite: Suite,
    catalog: Catalog,
    signature: str,
    family_name: str,
    cmptype: CompareType,
) -> None:
    """an operator's family and comparison; one in several families (int4's = is
    integer_ops' and also_ops', text's = text_ops' and text_pattern_ops', pt's first_ops'
    and second_ops') read in the one of smallest OID"""
    o = catalog.btree_cmp_op(op(suite, signature))
    assert o is not None
    assert (o.opfamily, o.cmptype) == (family(suite, family_name), cmptype)


@pytest.mark.parametrize(
    "signature,types",
    [
        ("=(int4,int4)", ("int4", "int4")),
        ("<(int4,int8)", ("int4", "int8")),
        ("<(date,timestamptz)", ("date", "timestamptz")),
        ("<>(int4,int4)", ("int4", "int4")),
        ("<>(text,text)", ("text", "text")),
    ],
)
def test_types(
    suite: Suite, catalog: Catalog, signature: str, types: tuple[str, str]
) -> None:
    """a comparison's two types, a <>'s too (its negator ='s, the same)"""
    o = catalog.btree_cmp_op(op(suite, signature))
    assert o is not None
    left, right = (suite.db.fetchval("SELECT $1::regtype::oid", t) for t in types)
    assert (o.lefttype, o.righttype) == (left, right)


@pytest.mark.parametrize(
    "signature",
    [
        "~~(text,text)",  # LIKE
        "+(int4,int4)",
        "@>(anyarray,anyarray)",  # a GIN operator
        "=(box,box)",  # strict, a comparison by its name, in no btree family
        "intro_cmp.~~~(int4,int4)",  # its negator is a <, not an =
    ],
)
def test_no_comparison(
    suite: Suite,
    fetched: dict[Oid, BtreeCmpOp],
    catalog: Catalog,
    signature: str,
) -> None:
    """an operator no btree family holds, nor its negator as an =, is not fetched, and is
    not in the Catalog's btree comparisons"""
    opno = op(suite, signature)
    assert opno not in fetched
    assert catalog.btree_cmp_op(opno) is None


def test_smallest_before_default(suite: Suite, catalog: Catalog) -> None:
    """pt's = is read in first_ops, the lower numbered, though second_ops is its default
    class's family: the two rules differ on this case"""
    first, second = family(suite, "first_ops"), family(suite, "second_ops")
    assert first < second
    eq = catalog.btree_cmp_op(op(suite, "intro_cmp.=(intro_cmp.pt,intro_cmp.pt)"))
    assert eq is not None
    assert eq.opfamily == first
