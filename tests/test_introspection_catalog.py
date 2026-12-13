"""Specific: the catalog's NULL sources (specific/introspection_catalog.sql)."""

from __future__ import annotations

import pytest
from support.claims import parse
from support.corpus import Query, skip_unless, specific
from support.pipeline import Run
from support.suite import Suite

QUERIES = specific("introspection_catalog")
# known gaps: strict xfails
LIMITS = {
    "check_a_is_not_null_only_c13_a": (
        "introspection reads NOT NULL constraints, not CHECK constraints"
    ),
}


@pytest.fixture(scope="module")
def runs(suite: Suite) -> dict[str, Run]:
    todo = [q for q in QUERIES if not q.requires - suite.features]
    return suite.run({q.id: (q.transformed, q.path) for q in todo if q.transformed})


@pytest.mark.parametrize("query", QUERIES, ids=lambda q: q.name)
def test_catalog_nullability(
    query: Query, suite: Suite, runs: dict[str, Run], request: pytest.FixtureRequest
) -> None:
    skip_unless(query, suite.features)
    if query.name in LIMITS:
        request.applymarker(pytest.mark.xfail(strict=True, reason=LIMITS[query.name]))
    run = runs[query.id]
    assert run.status == "ok", f"{run.status}: {run.error}"
    claim, ideal = run.claims[0].null, parse(query.meta["expect"])[0].null
    can = "can" if ideal == "⊤" else "cannot"
    assert claim == ideal, f"the engine says {claim}, a row {can} hold NULL"
