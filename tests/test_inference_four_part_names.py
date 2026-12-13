"""Specific: db.schema.table.column names (specific/inference_four_part_names.sql)."""

from __future__ import annotations

import pytest
from support.claims import show
from support.corpus import Query, specific
from support.oracle import Observed, contradictions
from support.pipeline import Run
from support.suite import Suite

QUERIES = specific("inference_four_part_names")


@pytest.fixture(scope="module")
def runs(suite: Suite) -> dict[str, tuple[Run, Observed]]:
    found = suite.run({q.id: (q.transformed, q.path) for q in QUERIES if q.transformed})
    seen = suite.observe({q.id: (q.text, q.path, q.given) for q in QUERIES})
    return {q.id: (found[q.id], seen[q.id]) for q in QUERIES}


@pytest.mark.parametrize("query", QUERIES, ids=lambda q: q.name)
def test_four_part(query: Query, runs: dict[str, tuple[Run, Observed]]) -> None:
    run, seen = runs[query.id]
    assert run.pg_error is None, run.pg_error
    assert run.status == "ok", run.error
    assert show(run.claims) == query.meta["expect"]
    problems = contradictions(run.claims, seen)
    assert not problems, "\n".join(problems)
