"""Specific: the :name parameter rules of sqlforge's rewrite (specific/params.sql)."""

from __future__ import annotations

import asyncpg
import pytest
from support.corpus import Query, specific
from support.suite import Suite

QUERIES = specific("params")
REWRITES = [q for q in QUERIES if "rewrite" in q.meta]
REFUSED = [q for q in QUERIES if q.refused == "rewrite"]
MISTAKES = [q for q in QUERIES if q.refused == "prepare"]


@pytest.mark.parametrize("query", REWRITES, ids=lambda q: q.name)
def test_rewrite(query: Query) -> None:
    assert query.transformed is not None, query.rewrite_error
    assert query.text == query.meta["rewrite"].replace("\\n", "\n")


@pytest.mark.parametrize("query", REFUSED, ids=lambda q: q.name)
def test_refused(query: Query) -> None:
    assert query.rewrite_error is not None, "the driver accepts it"
    assert query.meta["error"] in query.rewrite_error


@pytest.mark.parametrize("query", MISTAKES, ids=lambda q: q.name)
def test_mistakes_refused(suite: Suite, query: Query) -> None:
    with pytest.raises(asyncpg.PostgresError):
        suite.db.run(suite.db.conn.prepare(query.text))
