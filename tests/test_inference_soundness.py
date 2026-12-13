"""General: the engine's claims on every query, against PostgreSQL's rows."""

from __future__ import annotations

import pytest
from support.claims import show
from support.corpus import Query, corpus, skip_unless
from support.oracle import Observed, contradictions
from support.suite import Suite

QUERIES = [q for q in corpus().queries if q.refused is None]


@pytest.fixture(scope="module")
def seen(suite: Suite) -> dict[str, Observed]:
    todo = [q for q in QUERIES if not q.requires - suite.features and q.transformed]
    suite.run({q.id: (q.transformed, q.path) for q in todo if q.transformed})
    return suite.observe({q.id: (q.text, q.path, q.given) for q in todo})


@pytest.mark.parametrize("query", QUERIES, ids=lambda q: q.id)
def test_sound(query: Query, suite: Suite, seen: dict[str, Observed]) -> None:
    skip_unless(query, suite.features)
    run = suite.runs.get(query.id)
    # not read by the engine: nothing claimed
    if run is None or run.status != "ok":
        return
    problems = contradictions(run.claims, seen[query.id])
    assert not problems, "\n".join(problems) + f"\n   claims: {show(run.claims)}"
