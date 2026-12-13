"""General: every `-- expect:` against PostgreSQL's rows on the data sets."""

from __future__ import annotations

import pytest
from support.claims import parse
from support.corpus import Query, corpus, skip_unless
from support.oracle import Observed, contradictions
from support.suite import Suite

EXPECTED = [q for q in corpus().queries if q.refused is None and "expect" in q.meta]


@pytest.fixture(scope="module")
def seen(suite: Suite) -> dict[str, Observed]:
    todo = [q for q in EXPECTED if not q.requires - suite.features and q.transformed]
    suite.run({q.id: (q.transformed, q.path) for q in todo if q.transformed})
    return suite.observe(
        {q.id: (q.text, q.path, q.given) for q in todo},
        claims={q.id: parse(q.meta["expect"]) for q in todo},
    )


@pytest.mark.parametrize("query", EXPECTED, ids=lambda q: q.id)
def test_expect(query: Query, suite: Suite, seen: dict[str, Observed]) -> None:
    skip_unless(query, suite.features)
    assert query.transformed is not None, (
        f"the rewrite refuses it: {query.rewrite_error}"
    )
    run = suite.runs[query.id]
    assert run.pg_error is None, f"PostgreSQL rejects it: {run.pg_error}"
    problems = contradictions(parse(query.meta["expect"]), seen[query.id])
    assert not problems, "\n".join(problems) + f"\n   expect: {query.meta['expect']}"
