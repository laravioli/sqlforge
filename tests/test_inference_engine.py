"""General: the engine's claims on every query against its `-- expect:` (README.md)."""

from __future__ import annotations

from collections.abc import Callable

import pytest
from support.claims import UNSOUND, parse, precision, show
from support.corpus import Query, corpus, skip_unless
from support.oracle import refutes
from support.pipeline import Run
from support.suite import Suite

QUERIES = [q for q in corpus().queries if q.refused is None]


@pytest.fixture(scope="module")
def runs(suite: Suite) -> dict[str, Run]:
    todo = [q for q in QUERIES if not q.requires - suite.features]
    return suite.run({q.id: (q.transformed, q.path) for q in todo if q.transformed})


@pytest.mark.parametrize("query", QUERIES, ids=lambda q: q.id)
def test_claims(
    query: Query,
    suite: Suite,
    runs: dict[str, Run],
    record_property: Callable[[str, object], None],
) -> None:
    skip_unless(query, suite.features)
    assert query.transformed is not None, (
        f"the rewrite refuses it: {query.rewrite_error}"
    )
    run = runs[query.id]
    assert run.pg_error is None, f"PostgreSQL rejects it: {run.pg_error}"
    assert run.status != "crash", f"the engine failed: {run.error}"
    if query.meta.get("engine") == "bypass":
        assert run.status == "bypassed", f"expected bypassed, got {run.status}"
        return
    want = query.meta.get("expect")
    if want is None:
        pytest.skip("no expectation written yet")
    expected = parse(want)
    assert len(expected) == len(run.claims), (
        f"the expectation has {len(expected)} columns, the statement {len(run.claims)}"
    )
    # an imprecise claim passes: the conftest's precision report counts it
    kind = precision(expected, run.claims, run.status)
    record_property("precision", kind)
    record_property("claims", show(run.claims))
    error = f" ({run.error})" if run.status == "unsupported" else ""
    # test_expect.py's runs of the query, when this session ran it, tell which is wrong
    assert kind != UNSOUND, (
        f"unsound: engine says {show(run.claims)}{error}\n   expect      {want}\n"
        f"   the data:   {refutes(run.claims, suite.seen_claims.get(query.id))}"
    )
