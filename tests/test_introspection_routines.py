"""Specific: the routines the Fetcher fetches (ROUTINES), each as its kind's record, the
btree families' comparison support functions (COMPARISON_SUPPORT_FUNCTIONS), the types'
subscript handlers and the server's major, on schema intro_fn."""

from __future__ import annotations

import asyncio

import pytest
from support.suite import Suite

from sqlforge.introspection.fetch import Fetcher
from sqlforge.introspection.structures import (
    Aggregate,
    ArrayType,
    BaseType,
    Function,
    Oid,
    PGData,
    Routine,
    SubscriptableType,
    Volatility,
    WindowFunction,
)


@pytest.fixture(scope="module")
def fetched(suite: Suite) -> PGData:
    return asyncio.run(Fetcher.fetch(suite.dsn, []))


@pytest.fixture(scope="module")
def routines(fetched: PGData) -> dict[Oid, Routine]:
    return {r.oid: r for r in fetched.routines}


def fn(suite: Suite, signature: str) -> int:
    return suite.db.fetchval("SELECT $1::text::regprocedure::oid", signature)


def test_every_routine(suite: Suite, fetched: PGData) -> None:
    """every function, aggregate and window function of pg_proc, once; no procedure"""
    rows = suite.db.fetch("SELECT oid, prokind FROM pg_proc")
    assert len(fetched.routines) == len({r.oid for r in fetched.routines})
    assert {r.oid for r in fetched.routines} == {r[0] for r in rows if r[1] != b"p"}
    assert fn(suite, "intro_fn.proc(int)") not in {r.oid for r in fetched.routines}


@pytest.mark.parametrize(
    "signature,strict,volatility",
    [
        ("int4pl(int4,int4)", True, Volatility.IMMUTABLE),
        ("now()", True, Volatility.STABLE),
        ("random()", True, Volatility.VOLATILE),
        (
            "array_cat(anycompatiblearray,anycompatiblearray)",
            False,
            Volatility.IMMUTABLE,
        ),
        ("intro_fn.strict_immutable(int)", True, Volatility.IMMUTABLE),
        ("intro_fn.lax_stable(int)", False, Volatility.STABLE),
        ("intro_fn.unsaid(int)", False, Volatility.VOLATILE),
    ],
)
def test_function(
    suite: Suite,
    routines: dict[Oid, Routine],
    signature: str,
    strict: bool,
    volatility: Volatility,
) -> None:
    """a function's strictness and volatility: a user's created without a word is
    called on NULLs and volatile, PostgreSQL's defaults"""
    assert routines[fn(suite, signature)] == Function(
        fn(suite, signature), strict, volatility
    )


@pytest.mark.parametrize(
    "signature,transfn,initnull,finalfn",
    [
        ("count()", "int8inc(int8)", False, None),
        ("max(int4)", "int4larger(int4,int4)", True, None),
        ("avg(int4)", "int4_avg_accum(int8[],int4)", False, "int8_avg(int8[])"),
        ("intro_fn.sum_from_zero(int)", "int4pl(int4,int4)", False, None),
        ("intro_fn.largest(int)", "int4larger(int4,int4)", True, None),
        ("intro_fn.lax_sum(int)", "intro_fn.lax_step(int,int)", True, None),
        ("intro_fn.finished(int)", "int4pl(int4,int4)", True, "intro_fn.final(int)"),
        ("intro_fn.moving_sum(int)", "int4pl(int4,int4)", False, None),
    ],
)
def test_aggregate(
    suite: Suite,
    routines: dict[Oid, Routine],
    signature: str,
    transfn: str,
    initnull: bool,
    finalfn: str | None,
) -> None:
    """an aggregate's parts: its transition function, whether its state starts with no
    value (no INITCOND), its final function"""
    oid = fn(suite, signature)
    final = None if finalfn is None else fn(suite, finalfn)
    a = routines[oid]
    assert isinstance(a, Aggregate) and a.volatility is Volatility.IMMUTABLE
    assert (a.transfn, a.initnull, a.finalfn) == (fn(suite, transfn), initnull, final)


@pytest.mark.parametrize(
    "signature,mtransfn,minitnull,mfinalfn",
    [
        ("count()", "int8inc(int8)", False, None),
        ("avg(int4)", "int4_avg_accum(int8[],int4)", False, "int8_avg(int8[])"),
        ("sum(int4)", "int4_avg_accum(int8[],int4)", False, "int2int4_sum(int8[])"),
        ("max(int4)", None, True, None),
        ("intro_fn.moving_sum(int)", "int4pl(int4,int4)", True, None),
        ("intro_fn.sum_from_zero(int)", None, True, None),
    ],
)
def test_moving_aggregate(
    suite: Suite,
    routines: dict[Oid, Routine],
    signature: str,
    mtransfn: str | None,
    minitnull: bool,
    mfinalfn: str | None,
) -> None:
    """an aggregate's moving-aggregate implementation, which a window whose frame head
    moves runs: its transition function, whether its state starts with no value (no
    MINITCOND), its final function; none without an inverse transition function"""
    a = routines[fn(suite, signature)]
    assert isinstance(a, Aggregate)
    steps = [None if f is None else fn(suite, f) for f in (mtransfn, mfinalfn)]
    assert (a.mtransfn, a.minitnull, a.mfinalfn) == (steps[0], minitnull, steps[1])


def test_aggregate_steps_are_functions(routines: dict[Oid, Routine]) -> None:
    """every aggregate's transition and final functions, its moving implementation's
    too, are among the functions"""
    for r in routines.values():
        if isinstance(r, Aggregate):
            for f in (r.transfn, r.finalfn, r.mtransfn, r.mfinalfn):
                assert f is None or isinstance(routines[f], Function), r


@pytest.mark.parametrize("signature", ["row_number()", "lag(anyelement)"])
def test_window_function(
    suite: Suite, routines: dict[Oid, Routine], signature: str
) -> None:
    """a window function is a record of its own: its strictness isn't used"""
    oid = fn(suite, signature)
    assert routines[oid] == WindowFunction(oid, Volatility.IMMUTABLE)


def test_every_comparison_support_function(suite: Suite, fetched: PGData) -> None:
    """each btree family's comparison support function, per pair of types, once; every
    operator a btree family holds has its pair's there (get_opfamily_proc finds it)"""
    procs = suite.db.fetch(
        "SELECT p.amprocfamily, p.amproclefttype, p.amprocrighttype, p.amproc::oid"
        " FROM pg_amproc p JOIN pg_opfamily f ON f.oid = p.amprocfamily"
        " JOIN pg_am m ON m.oid = f.opfmethod"
        " WHERE m.amname = 'btree' AND p.amprocnum = 1"
    )
    found = {
        (s.opfamily, s.lefttype, s.righttype): s.proc
        for s in fetched.cmp_support_functions
    }
    assert len(found) == len(fetched.cmp_support_functions)
    assert found == {(r[0], r[1], r[2]): r[3] for r in procs}
    members = suite.db.fetch(
        "SELECT a.amopfamily, a.amoplefttype, a.amoprighttype FROM pg_amop a"
        " JOIN pg_am m ON m.oid = a.amopmethod WHERE m.amname = 'btree'"
    )
    assert {(r[0], r[1], r[2]) for r in members} <= set(found)


@pytest.mark.parametrize(
    "operator,family_name,compare",
    [
        ("=(int4,int4)", "integer_ops", "btint4cmp(int4,int4)"),
        ("<(int4,int8)", "integer_ops", "btint48cmp(int4,int8)"),
        ("<(text,text)", "text_ops", "bttextcmp(text,text)"),
        ("~<~(text,text)", "text_pattern_ops", "bttext_pattern_cmp(text,text)"),
        ("=(int4,int4)", "also_ops", "btint4cmp(int4,int4)"),
        ("intro_cmp.===(int4,int4)", "mine_ops", "btint4cmp(int4,int4)"),
        (
            "intro_cmp.<(intro_cmp.pt,intro_cmp.pt)",
            "first_ops",
            "intro_cmp.pt_cmp(intro_cmp.pt,intro_cmp.pt)",
        ),
        (
            "intro_fn.<(intro_fn.pt,intro_fn.pt)",
            "lax_ops",
            "intro_fn.pt_cmp_lax(intro_fn.pt,intro_fn.pt)",
        ),
        (
            "intro_fn.<(intro_fn.pt,intro_fn.pt)",
            "strict_ops",
            "intro_fn.pt_cmp(intro_fn.pt,intro_fn.pt)",
        ),
    ],
)
def test_comparison_support_function(
    suite: Suite, fetched: PGData, operator: str, family_name: str, compare: str
) -> None:
    """the comparison support function of a btree operator's two types in a family: an
    operator in two families has one in each (intro_fn's < on pt, its lax_ops' not
    strict)"""
    left, right = suite.db.fetch(
        "SELECT oprleft, oprright FROM pg_operator WHERE oid = $1::text::regoperator",
        operator,
    )[0]
    family = suite.db.fetchval(
        "SELECT f.oid FROM pg_opfamily f JOIN pg_am m ON m.oid = f.opfmethod"
        " WHERE m.amname = 'btree' AND f.opfname = $1",
        family_name,
    )
    found = {
        (s.opfamily, s.lefttype, s.righttype): s.proc
        for s in fetched.cmp_support_functions
    }
    assert found[(family, left, right)] == fn(suite, compare)


@pytest.mark.parametrize(
    "type_name,handler",
    [
        ("integer[]", "array_subscript_handler(internal)"),
        ("intro_fn.pt[]", "array_subscript_handler(internal)"),
        ("jsonb", "jsonb_subscript_handler(internal)"),
        ("point", "raw_array_subscript_handler(internal)"),
        ("text", None),
        ("intro_fn.pt", None),
    ],
)
def test_subscript_handler(
    suite: Suite, fetched: PGData, type_name: str, handler: str | None
) -> None:
    """a type's subscript handler, the C code a[1] or j['k'] runs; none for a type
    without subscripts"""
    oid = suite.db.fetchval("SELECT $1::text::regtype::oid", type_name)
    match fetched.types[oid]:
        case SubscriptableType(subscript=found):
            assert handler is not None and found == fn(suite, handler)
        case _:
            assert handler is None


@pytest.mark.parametrize(
    "type_name,cls",
    [
        ("integer[]", ArrayType),
        ("intro_fn.pt[]", ArrayType),
        ("int2vector", ArrayType),
        ("jsonb", SubscriptableType),
        ("point", SubscriptableType),
        ("name", SubscriptableType),
        ("text", BaseType),
    ],
)
def test_type_class(suite: Suite, fetched: PGData, type_name: str, cls: type) -> None:
    """an array by PostgreSQL's test (an element type and array_subscript_handler), a
    base type with a subscript handler of its own, or one without"""
    oid = suite.db.fetchval("SELECT $1::text::regtype::oid", type_name)
    assert type(fetched.types[oid]) is cls


def test_major(suite: Suite, fetched: PGData) -> None:
    """the server's major version"""
    num = int(suite.db.fetchval("SELECT current_setting('server_version_num')"))
    assert fetched.major == num // 10000
