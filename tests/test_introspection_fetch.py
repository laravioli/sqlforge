"""General: PostgreSQL prepares every query, or refuses it as marked."""

from __future__ import annotations

import pytest
from support.corpus import Query, corpus, skip_unless
from support.pipeline import Run
from support.suite import Suite

QUERIES = [q for q in corpus().queries if q.refused != "rewrite"]


@pytest.fixture(scope="module")
def runs(suite: Suite) -> dict[str, Run]:
    todo = [q for q in QUERIES if not q.requires - suite.features]
    return suite.run({q.id: (q.transformed, q.path) for q in todo if q.transformed})


@pytest.mark.parametrize("query", QUERIES, ids=lambda q: q.id)
def test_prepare(query: Query, suite: Suite, runs: dict[str, Run]) -> None:
    skip_unless(query, suite.features)
    assert query.transformed is not None, (
        f"the rewrite refuses it: {query.rewrite_error}"
    )
    run = runs[query.id]
    if query.refused == "prepare":
        assert run.pg_error is not None, "PostgreSQL prepares it"
        return
    assert run.pg_error is None, f"PostgreSQL rejects it: {run.pg_error}"
