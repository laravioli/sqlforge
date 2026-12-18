"""General: every `-- expect:` against PostgreSQL's rows on the data sets."""

from __future__ import annotations

from collections.abc import Callable

import pytest
from support.claims import parse
from support.corpus import Query, corpus, skip_unless
from support.oracle import Observed, contradictions, unwitnessed
from support.suite import Suite

EXPECTED = [q for q in corpus().queries if q.refused is None and "expect" in q.meta]


@pytest.fixture(scope="module")
def seen(suite: Suite) -> dict[str, Observed]:
    todo = [q for q in EXPECTED if not q.requires - suite.features and q.transformed]
    suite.run({q.id: (q.transformed, q.path) for q in todo if q.transformed})
    return suite.observe(
        {q.id: (q.text, q.path, q.given) for q in todo},
        claims={q.id: parse(q.meta["expect"]) for q in todo},
        witnesses={q.id: q.witnesses for q in todo if q.witnesses},
    )


@pytest.mark.parametrize("query", EXPECTED, ids=lambda q: q.id)
def test_expect(
    query: Query,
    suite: Suite,
    seen: dict[str, Observed],
    record_property: Callable[[str, object], None],
) -> None:
    skip_unless(query, suite.features)
    assert query.transformed is not None, (
        f"the rewrite refuses it: {query.rewrite_error}"
    )
    run = suite.runs[query.id]
    assert run.pg_error is None, f"PostgreSQL rejects it: {run.pg_error}"
    expected = parse(query.meta["expect"])
    observed = seen[query.id]
    assert not observed.witness_errors, "\n".join(observed.witness_errors)
    problems = contradictions(expected, observed)
    assert not problems, "\n".join(problems) + f"\n   expect: {query.meta['expect']}"
    # what it allows and no run showed: a loose expectation, or data that never reach
    # the case; but what the query declares no run can show (the conftest's report)
    unshown = unwitnessed(expected, observed)
    missing = [item for item in unshown if item not in query.unwitnessable]
    record_property("unwitnessed", missing)
    record_property("unwitnessable", len(query.unwitnessable))
    shown = [item for item in query.unwitnessable if item not in unshown]
    assert not shown, "declared unwitnessable, yet a run shows it: " + "; ".join(shown)
    # the default data sets witness every outcome; another seed draws other rows
    if suite.seed == 0:
        assert not missing, (
            "no run shows " + "; ".join(missing) + ": add a `-- witness:`, or correct "
            f"the expectation (README.md)\n   expect: {query.meta['expect']}"
        )
