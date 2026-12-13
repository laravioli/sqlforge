"""Specific: name resolution on zz_names' own data (inference_names.sql)."""

from __future__ import annotations

import pytest
from fuzzer import names
from support.claims import show
from support.corpus import Query, specific
from support.pipeline import Run
from support.suite import Suite

QUERIES = specific("inference_names")


@pytest.fixture(scope="module")
def checked(suite: Suite) -> dict[str, tuple[Run, list[str]]]:
    runs = suite.run({q.id: (q.transformed, q.path) for q in QUERIES if q.transformed})
    valid = {q.id: (q.text, runs[q.id]) for q in QUERIES if runs[q.id].pg_error is None}
    unsound = names.unsound(suite, valid)
    return {q.id: (runs[q.id], unsound.get(q.id, [])) for q in QUERIES}


@pytest.mark.parametrize("query", QUERIES, ids=lambda q: q.name)
def test_claims_sound(query: Query, checked: dict[str, tuple[Run, list[str]]]) -> None:
    run, problems = checked[query.id]
    assert run.pg_error is None, f"PostgreSQL rejects it: {run.pg_error}"
    assert not problems, "\n".join(problems[:3]) + f"\n   claims {show(run.claims)}"
