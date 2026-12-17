"""Specific: the catalog's NULL sources (specific/introspection_catalog.sql)."""

from __future__ import annotations

from collections.abc import Callable

import pytest
from support.claims import UNSOUND, Claim, parse, precision, show
from support.corpus import Query, skip_unless, specific
from support.pipeline import Run
from support.suite import Suite

QUERIES = specific("introspection_catalog")


@pytest.fixture(scope="module")
def runs(suite: Suite) -> dict[str, Run]:
    todo = [q for q in QUERIES if not q.requires - suite.features]
    return suite.run({q.id: (q.transformed, q.path) for q in todo if q.transformed})


@pytest.mark.parametrize("query", QUERIES, ids=lambda q: q.name)
def test_catalog_nullability(
    query: Query,
    suite: Suite,
    runs: dict[str, Run],
    record_property: Callable[[str, object], None],
) -> None:
    skip_unless(query, suite.features)
    run = runs[query.id]
    assert run.pg_error is None, f"PostgreSQL rejects it: {run.pg_error}"
    assert run.status != "crash", f"the engine failed: {run.error}"
    # the column's nullability only: what its expectation is about
    claim = [Claim(run.claims[0].null)]
    ideal = [Claim(parse(query.meta["expect"])[0].null)]
    kind = precision(ideal, claim, run.status)
    record_property("precision", kind)
    record_property("claims", show(claim))
    can = "can" if ideal[0].null == "⊤" else "cannot"
    assert kind != UNSOUND, (
        f"unsound: the engine says {claim[0]}, a row {can} hold NULL"
    )
