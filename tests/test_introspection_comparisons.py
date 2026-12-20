"""Specific: the operators the Fetcher fetches (OPERATORS), each read in one btree family
or none, and the Catalog's btree comparisons, on schema intro_cmp."""

from __future__ import annotations

import asyncio

import pytest
from support.suite import Suite

from sqlforge.inference.catalog import Catalog
from sqlforge.introspection.fetch import Fetcher
from sqlforge.introspection.structures import Oid, Operator
from sqlforge.tree.enums import CompareType

LT, LE, EQ, GE, GT, NE = (
    CompareType.COMPARE_LT,
    CompareType.COMPARE_LE,
    CompareType.COMPARE_EQ,
    CompareType.COMPARE_GE,
    CompareType.COMPARE_GT,
    CompareType.COMPARE_NE,
)


@pytest.fixture(scope="module")
def fetched(suite: Suite) -> dict[Oid, Operator]:
    operators = asyncio.run(Fetcher.fetch(suite.dsn, [])).operators
    return {o.opno: o for o in operators}


@pytest.fixture(scope="module")
def catalog(fetched: dict[Oid, Operator]) -> Catalog:
    return Catalog({}, list(fetched.values()))


def op(suite: Suite, signature: str) -> int:
    return suite.db.fetchval("SELECT $1::text::regoperator::oid", signature)


def family(suite: Suite, name: str) -> int:
    return suite.db.fetchval(
        "SELECT f.oid FROM pg_opfamily f JOIN pg_am m ON m.oid = f.opfmethod"
        " WHERE m.amname = 'btree' AND f.opfname = $1",
        name,
    )


def test_every_operator(suite: Suite, fetched: dict[Oid, Operator]) -> None:
    """every operator of pg_operator, once"""
    operators = suite.db.fetch("SELECT oid FROM pg_operator")
    assert set(fetched) == {r[0] for r in operators}
    assert len(fetched) == len(operators)


def test_every_btree_member(suite: Suite, fetched: dict[Oid, Operator]) -> None:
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
        assert o.family in families, opno
        assert o.cmptype == families[o.family], opno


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
        ("intro_cmp.<(intro_cmp.pt,intro_cmp.pt)", "second_ops", LT),
        ("intro_cmp.=(intro_cmp.pt,intro_cmp.pt)", "second_ops", EQ),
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
    and second_ops') read in its left type's default class's family"""
    o = catalog.btree[op(suite, signature)]
    assert (o.family, o.cmptype) == (family(suite, family_name), cmptype)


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
    suite: Suite, fetched: dict[Oid, Operator], catalog: Catalog, signature: str
) -> None:
    """an operator no btree family holds, nor its negator as an =, is fetched with no
    family and no comparison, and is not in the Catalog's btree comparisons"""
    opno = op(suite, signature)
    assert (fetched[opno].family, fetched[opno].cmptype) == (None, None)
    assert opno not in catalog.btree


def test_default_before_lowest(suite: Suite, catalog: Catalog) -> None:
    """pt's = is read in second_ops, its default class's family, though first_ops is the
    lower numbered: the two rules differ on this case"""
    first, second = family(suite, "first_ops"), family(suite, "second_ops")
    assert first < second
    eq = catalog.btree[op(suite, "intro_cmp.=(intro_cmp.pt,intro_cmp.pt)")]
    assert eq.family == second
