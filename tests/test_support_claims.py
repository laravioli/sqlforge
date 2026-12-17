"""Specific: a claim against the perfect one, the precision tests' verdict (no SQL)."""

from __future__ import annotations

import pytest
from support.claims import (
    DETAIL,
    MAYBE,
    NO_ROW,
    PERFECT,
    UNSOUND,
    compare,
    judge,
    parse,
    precision,
)

# (expectation, claims, verdict)
CASES = [
    ("NN", "NN", PERFECT),
    ("⊤", "⊤", PERFECT),
    ("⊥", "⊥", PERFECT),
    ("NN@fz.acct", "NN@fz.acct", PERFECT),
    ("NN[NN]", "NN[NN]", PERFECT),
    # the table and the elements are judged only when the expectation writes them
    ("NN", "NN@fz.acct", PERFECT),
    ("NN", "NN[⊤]", PERFECT),
    ("NN", "⊤", MAYBE),
    ("NUL", "⊤", MAYBE),
    ("⊥", "NN", NO_ROW),
    ("⊥", "NUL", NO_ROW),
    ("⊥", "⊤", NO_ROW),
    ("NN@fz.acct", "NN", DETAIL),
    ("NN[NN]", "NN", DETAIL),
    ("NN[NN]", "NN[⊤]", DETAIL),
    ("NN[NN@fz.acct]", "NN[NN]", DETAIL),
    # ⊤ claimed on a row of the table: the nullability is the gap
    ("NN@fz.acct", "⊤", MAYBE),
    ("⊤", "NN", UNSOUND),
    ("⊤", "NUL", UNSOUND),
    ("NN", "NUL", UNSOUND),
    ("NUL", "NN", UNSOUND),
    ("NN", "⊥", UNSOUND),
    ("⊤", "⊥", UNSOUND),
    ("NN@fz.acct", "NN@pz.t", UNSOUND),
    ("NN[⊤]", "NN[NN]", UNSOUND),
    ("NN[NN]", "⊤[NUL]", UNSOUND),
    # a query: unsound if one column is, else its first gap in GAPS' order
    ("NN NN", "NN NN", PERFECT),
    ("NN NN", "NN ⊤", MAYBE),
    ("NN@fz.acct NN", "NN ⊤", MAYBE),
    ("⊥ ⊥", "⊥ NN", NO_ROW),
    ("NN ⊤", "⊤ NN", UNSOUND),
]


@pytest.mark.parametrize(("want", "got", "verdict"), CASES)
def test_judge(want: str, got: str, verdict: str) -> None:
    assert judge(parse(want), parse(got)) == verdict


@pytest.mark.parametrize("status", ["unsupported", "bypassed"])
def test_gap_of_a_query_not_analysed(status: str) -> None:
    """every column ⊤: the gap is named by the engine's status"""
    assert precision(parse("NN NN"), parse("⊤ ⊤"), status) == status
    assert precision(parse("⊤ ⊤"), parse("⊤ ⊤"), status) == PERFECT


def test_unsound_is_unsound_whatever_the_status() -> None:
    assert precision(parse("⊤"), parse("NN"), "ok") == UNSOUND


# (this run's claims, the recorded ones, the change)
CHANGES = [
    ("NN ⊤", "NN ⊤", "same"),
    ("NN NN", "NN ⊤", "more precise"),
    ("NN@fz.acct", "NN", "more precise"),
    ("NN[NN]", "NN", "more precise"),
    ("NN[NN]", "NN[⊤]", "more precise"),
    ("⊥", "NN", "more precise"),
    ("⊤", "NN", "less precise"),
    ("NN", "NN@fz.acct", "less precise"),
    ("NN@pz.t", "NN@fz.acct", "less precise"),
    ("NN", "NN[NN]", "less precise"),
    ("NN[⊤]", "NN[NN]", "less precise"),
    # neither below nor above: NUL excludes the values NN allows
    ("NUL", "NN", "less precise"),
    # one column gains, another loses: a loss
    ("NN ⊤", "⊤ NN", "less precise"),
    # another number of columns: the query changed, no column compares
    ("NN NN", "NN", "less precise"),
]


@pytest.mark.parametrize(("new", "old", "change"), CHANGES)
def test_compare(new: str, old: str, change: str) -> None:
    assert compare(new, old) == change
