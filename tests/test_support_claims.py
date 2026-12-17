"""Specific: a claim against the perfect one, the precision tests' verdict (no SQL)."""

from __future__ import annotations

import pytest
from support.claims import (
    DETAIL,
    MAYBE,
    NO_ROW,
    PERFECT,
    UNSOUND,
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
