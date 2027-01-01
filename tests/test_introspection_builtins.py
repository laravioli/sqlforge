"""Specific: the built-ins files of the server's major (sqlforge/introspection/builtins/)
against the server: each entry a built-in of the kind its table says, named as
PostgreSQL names it, no aggregate both in the files and decided by its catalog parts,
and its functions called on edge values."""

from __future__ import annotations

import random
import re
from collections.abc import Iterator
from dataclasses import dataclass
from importlib import import_module
from pathlib import Path

import asyncpg
import pytest
from fuzzer import values
from support.suite import Suite

from sqlforge.config import SUPPORTED_MAJORS
from sqlforge.introspection.builtins import Builtins, NoRowWith, NoRowWithAll, NullWhen

# calls per function, of edge values drawn by the suite's seed
SAMPLES = 4


@dataclass(frozen=True)
class Proc:
    name: str
    kind: str
    strict: bool
    volatility: str
    args: list[str]
    retset: bool
    rowtype: bool  # its result a row type: record, a composite (type_is_rowtype)


@pytest.fixture(scope="module")
def major(suite: Suite) -> int:
    num = int(suite.db.fetchval("SELECT current_setting('server_version_num')"))
    return num // 10000


@pytest.fixture(scope="module")
def builtins(major: int) -> Builtins:
    return Builtins.load(major)


@pytest.fixture(scope="module")
def procs(suite: Suite) -> dict[int, Proc]:
    rows = suite.db.fetch(
        "SELECT p.oid, p.proname, p.prokind::text, p.proisstrict, p.provolatile::text,"
        " p.proargtypes::regtype[]::text[], p.proretset,"
        " p.prorettype = 'record'::regtype OR t.typtype = 'c'"
        " FROM pg_proc p JOIN pg_type t ON t.oid = p.prorettype WHERE p.oid < 16384"
    )
    return {r[0]: Proc(*r[1:]) for r in rows}


def never_null(builtins: Builtins) -> set[int]:
    """the functions the files read never NULL"""
    return {o for o, rule in builtins.functions.items() if rule == "never_null"}


def null_when(builtins: Builtins) -> dict[int, NullWhen]:
    """the functions the hand file reads NULL as some of their arguments are"""
    return {o: r for o, r in builtins.functions.items() if isinstance(r, NullWhen)}


def test_every_supported_major_has_a_file() -> None:
    """a major sqlforge reads has its file"""
    for major in SUPPORTED_MAJORS:
        Builtins.load(major)


def test_entries_are_builtins_of_their_kind(
    suite: Suite, builtins: Builtins, procs: dict[int, Proc]
) -> None:
    """each entry is a built-in routine of its table's kind: a function, one that isn't
    strict for NULL_WHEN, an aggregate, a window function, a subscript handler"""
    handlers = {
        r[0] for r in suite.db.fetch("SELECT DISTINCT typsubscript::oid FROM pg_type")
    }
    assert {procs[o].kind for o in never_null(builtins)} == {"f"}
    # no query gives an internal value to a function: such claims were never read
    assert not [o for o in never_null(builtins) if "internal" in procs[o].args]
    when = null_when(builtins)
    assert all(procs[o].kind == "f" and not procs[o].strict for o in when)
    assert {procs[o].kind for o in builtins.aggregates} == {"a"}
    assert {procs[o].kind for o in builtins.window_functions} == {"w"}
    assert builtins.fetch_strict <= handlers
    assert all(procs[o].kind == "f" and procs[o].retset for o in builtins.set_returning)


def test_signatures(suite: Suite, major: int) -> None:
    """each routine is named as regprocedure writes it: concat_ws(text,"any"), the
    generated file's comments and the hand file's signatures"""
    generated = import_module(f"sqlforge.introspection.builtins.pg{major}")
    hand = import_module(f"sqlforge.introspection.builtins.pg{major}_hand")
    text = Path(str(generated.__file__)).read_text()
    lines = re.findall(r"^    (\d+),  # (.+)$", text, re.MULTILINE)
    named = {int(o): s for o, s in lines}
    for table in (
        hand.NEVER_NULL,
        hand.MAYBE_NULL,
        hand.NULL_WHEN,
        hand.AGGREGATES,
        hand.WINDOW_FUNCTIONS,
        hand.FETCH_STRICT,
        hand.SET_RETURNING,
    ):
        named |= {e.oid: e.signature for e in table}
    rows = suite.db.fetch(
        "SELECT oid, oid::regprocedure::text FROM pg_proc WHERE oid = ANY($1)",
        list(named),
    )
    assert {r[0]: r[1] for r in rows} == named


def test_maybe_null_left_out(major: int, builtins: Builtins) -> None:
    """a routine the hand file reads maybe NULL (icu_unicode_version(), NULL without ICU)
    is in no table saying never NULL"""
    hand = import_module(f"sqlforge.introspection.builtins.pg{major}_hand")
    maybe = {e.oid for e in hand.MAYBE_NULL}
    assert maybe
    assert not maybe & (never_null(builtins) | builtins.window_functions.keys())


def test_no_aggregate_from_both(suite: Suite, builtins: Builtins) -> None:
    """the files hold no aggregate its catalog parts decide: no final function, a strict
    transition function they list"""
    rows = suite.db.fetch(
        "SELECT a.aggfnoid::oid, a.aggfinalfn::oid, a.aggtransfn::oid, p.proisstrict"
        " FROM pg_aggregate a JOIN pg_proc p ON p.oid = a.aggtransfn"
    )
    never = never_null(builtins)
    for oid, finalfn, transfn, strict in rows:
        decided = finalfn == 0 and strict and transfn in never
        assert not (decided and oid in builtins.aggregates), oid


def _calls(
    suite: Suite, oid: int, p: Proc, rng: random.Random, nulls: bool
) -> Iterator[tuple[str, list[bool]]]:
    """calls of a function on edge values, each argument NULL now and then when nulls,
    with which arguments are NULL. Its arguments are of its types, so the call is of it,
    but for a polymorphic one: another of its name may take the types drawn, and its
    tree (the extension's) must name it"""
    polymorphic = any(t not in values.POOLS for t in p.args)
    for _ in range(SAMPLES):
        types = values.instantiate(rng, p.args)
        isnull = [nulls and rng.random() < 0.4 for _ in types]
        args = [
            values.null(t) if n else values.value(rng, t)
            for t, n in zip(types, isnull, strict=True)
        ]
        call = f'pg_catalog."{p.name}"({", ".join(args)})'
        if not polymorphic or _calls_it(suite, f"SELECT {call}", oid):
            yield call, isnull


def _calls_it(suite: Suite, sql: str, oid: int, field: str = "funcid") -> bool:
    try:
        tree = suite.db.tree(sql) or ""
    except asyncpg.PostgresError:
        return False
    return f":{field} {oid} " in tree


def _callable(p: Proc) -> bool:
    """a function the probes can call with no side effect: not volatile, returning no
    set, its arguments of types the edge values hold. A variadic one gets one value for
    its variadic part, as written without VARIADIC: right for "any" (concat_ws), refused
    for an array type"""
    return (
        p.volatility != "v"
        and not p.retset
        and bool(p.args)
        and all(values.supported(t) for t in p.args)
    )


def _is_null(suite: Suite, call: str) -> bool | None:
    """whether the call is NULL, its own NULL (a row of NULL fields isn't); None when
    PostgreSQL refuses the edge values"""
    try:
        return suite.db.fetchval(f"SELECT ({call}) IS NOT DISTINCT FROM NULL")
    except asyncpg.PostgresError:
        return None


def test_never_null_on_edge_values(
    suite: Suite, builtins: Builtins, procs: dict[int, Proc]
) -> None:
    """a function the files say is never NULL returns no NULL on values"""
    rng = random.Random(f"builtins:{suite.seed}")
    wrong = []
    for oid in sorted(never_null(builtins)):
        if not _callable(procs[oid]):
            continue
        for call, _ in _calls(suite, oid, procs[oid], rng, nulls=False):
            if _is_null(suite, call):
                wrong.append(call)
    assert not wrong, "\n".join(wrong[:20])


def test_null_when_on_edge_values(
    suite: Suite, builtins: Builtins, procs: dict[int, Proc]
) -> None:
    """a function the hand file reads by its arguments' NULLs is NULL as they say"""
    rng = random.Random(f"builtins_null_when:{suite.seed}")
    wrong = []
    for oid, rule in sorted(null_when(builtins).items()):
        if not _callable(procs[oid]):
            continue
        for call, isnull in _calls(suite, oid, procs[oid], rng, nulls=True):
            null = _is_null(suite, call)
            if null is not None and null != _null(rule, isnull):
                wrong.append(f"{call}: {'NULL' if null else 'not NULL'}")
    assert not wrong, "\n".join(wrong[:20])


def _null(rule: NullWhen, isnull: list[bool]) -> bool:
    picked = [isnull[i] for i in rule.args]
    return all(picked) if rule.all else any(picked)


def test_aggregates_on_edge_rows(
    suite: Suite, builtins: Builtins, procs: dict[int, Proc]
) -> None:
    """an aggregate the hand file reads is NULL as its rule says: over no row, over a
    row of values, over a row with one argument NULL or all of them, and over a moving
    frame whose rows are those (its moving-aggregate implementation, H.98)"""
    rng = random.Random(f"builtins_aggregates:{suite.seed}")
    wrong = []
    for oid, rule in sorted(builtins.aggregates.items()):
        if not all(values.supported(t) for t in procs[oid].args):
            continue
        for _ in range(SAMPLES):
            types = values.instantiate(rng, procs[oid].args)
            row = [values.value(rng, t) for t in types]
            columns = ", ".join(f"a{i}" for i in range(len(types)))
            call = f'pg_catalog."{procs[oid].name}"({columns})'
            frame = f"{call} OVER (ORDER BY n ROWS BETWEEN 1 PRECEDING AND CURRENT ROW)"
            one_row = (
                f"SELECT {call} FROM (VALUES (1, {', '.join(row)})) t(n, {columns})"
            )
            if not _calls_it(suite, one_row, oid, "aggfnoid"):
                continue
            # whether no row gives NULL, and the arguments whose NULL skips a row
            match rule:
                case "never_null":
                    no_row, skips = False, set[int]()
                case NoRowWith(args=args):
                    no_row, skips = True, set(args)
                case NoRowWithAll():
                    no_row, skips = True, set(range(len(types)))
            expected = {f"{one_row} WHERE false": no_row, one_row: False}
            # a row of values, then two with these arguments NULL: a row counts when
            # the arguments the rule reads aren't
            for nulled in [{i} for i in range(len(types))] + [set(range(len(types)))]:
                nulls = ", ".join(
                    values.null(t) if i in nulled else v
                    for i, (t, v) in enumerate(zip(types, row, strict=True))
                )
                rows = f"(VALUES (1, {', '.join(row)}), (2, {nulls}), (3, {nulls}))"
                rows += f" t(n, {columns})"
                null = bool(nulled & skips)
                expected[f"SELECT {call} FROM {rows} WHERE n = 2"] = null
                # the last row's frame holds rows 2 and 3
                expected[f"SELECT {frame} FROM {rows} ORDER BY n DESC LIMIT 1"] = null
            for sql, null in expected.items():
                got = _is_null(suite, f"({sql})")
                if got is not None and got != null:
                    wrong.append(f"{sql}: {'NULL' if got else 'not NULL'}")
    assert not wrong, "\n".join(wrong[:20])


def test_set_returning_on_edge_values(
    suite: Suite, builtins: Builtins, procs: dict[int, Proc]
) -> None:
    """a set-returning function's first rows hold no NULL at the columns the files say,
    called in a select list (a value per call stops at LIMIT: generate_series over an
    edge range would fill a tuplestore in FROM)"""
    rng = random.Random(f"builtins_set_returning:{suite.seed}")
    wrong = []
    for oid, rule in sorted(builtins.set_returning.items()):
        p = procs[oid]
        if p.volatility == "v" or not all(values.supported(t) for t in p.args):
            continue
        calls = [c for c, _ in _calls(suite, oid, p, rng, nulls=False)]
        for call in calls if p.args else [f'pg_catalog."{p.name}"()']:
            rows = f"(SELECT {call} AS r LIMIT 100) AS s"
            sql = (
                f"SELECT (s.r).* FROM {rows}"
                if p.rowtype
                else f"SELECT s.r FROM {rows}"
            )
            try:
                found = suite.db.fetch(sql)
            except asyncpg.PostgresError:  # refused edge values: nothing to see
                continue
            if any(row[i] is None for row in found for i in rule.never):
                wrong.append(call)
    assert not wrong, "\n".join(wrong[:20])
