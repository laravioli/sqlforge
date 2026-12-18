"""Specific: the expectations' other side (README.md, "How the expectations are
written"): what a claim allows that no run showed, the engine-side verdict, and the
report, in a pytest session of its own (pytester, as test_support_precision.py; no SQL)."""

from __future__ import annotations

import shutil
from pathlib import Path

import pytest
from support.claims import parse
from support.oracle import Observed, Seen, refutes, unwitnessed

TESTS = Path(__file__).resolve().parent


def ran(*columns: Seen, elements: dict[int, Seen] | None = None) -> Observed:
    """one run that showed these columns"""
    return Observed(columns=list(columns), elements=elements or {}, runs=1)


def test_what_each_claim_allows() -> None:
    nothing = ran(Seen(), Seen(), Seen(), Seen())
    assert unwitnessed(parse("⊤ NN NUL ⊥"), nothing) == [
        "column 1: ⊤ without a NULL",
        "column 1: ⊤ without a value",
        "column 2: NN without a row",
        "column 3: NUL without a row",
    ]
    shown = ran(Seen(null=True, value=True), Seen(value=True), Seen(null=True), Seen())
    assert unwitnessed(parse("⊤ NN NUL ⊥"), shown) == []


def test_elements_tables_and_no_run() -> None:
    obs = ran(Seen(value=True), elements={0: Seen(value=True)})
    assert unwitnessed(parse("NN[⊤]"), obs) == ["column 1: elements ⊤ without a NULL"]
    # a table allows no outcome of its own, elements ⊥ none
    assert unwitnessed(parse("NN@fz.acct[⊥]"), obs) == []
    assert unwitnessed(parse("NN[NN]"), Observed()) == [
        "column 1: NN without a row",
        "column 1: elements NN without a row",
    ]


def test_the_engine_side() -> None:
    assert refutes(parse("NN"), ran(Seen(null=True, value=True))) == (
        "column 1: claimed NN, PostgreSQL returned NULL: the engine is wrong"
    )
    assert refutes(parse("NN"), ran(Seen(value=True))).endswith("may be too loose")
    assert refutes(parse("NN"), None) == "no run of test_expect.py to tell"


@pytest.fixture
def inner(pytester: pytest.Pytester) -> pytest.Pytester:
    """a session with this suite's conftest and support"""
    pytester.makeconftest((TESTS / "conftest.py").read_text())
    shutil.copytree(TESTS / "support", pytester.path / "support")
    return pytester


def test_the_report(inner: pytest.Pytester) -> None:
    inner.makepyfile(
        test_e="""
import pytest

UNSHOWN = {
    "q1": [],
    "q2": ["column 1: ⊤ without a NULL"],
    "q3": ["column 2: NN without a row", "column 3: ⊤ without a NULL"],
}


@pytest.mark.parametrize("name", list(UNSHOWN))
def test_e(name, record_property):
    record_property("unwitnessed", UNSHOWN[name])
    record_property("unwitnessable", 2 if name == "q1" else 0)
"""
    )
    result = inner.runpytest_subprocess("-p", "no:cacheprovider")
    out = result.stdout.str()
    assert result.ret == 0
    assert "2 of 3 expectations allow an outcome no run showed" in out
    assert (
        "2 outcomes declared unwitnessable (-- unwitnessable:, README.md), in 1" in out
    )
    assert "  ⊤ without a NULL: 2" in out and "  NN without a row: 1" in out
    assert "  q3: column 2: NN without a row; column 3: ⊤ without a NULL" in out
