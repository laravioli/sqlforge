"""Specific: every type a statement's tree names is fetched (README.md), so the engine
finds each expression's type (expr_type) in the catalog."""

from __future__ import annotations

import pytest
from support.corpus import Query, corpus, skip_unless
from support.pipeline import Run, tree_types
from support.suite import Suite

from sqlforge.tree import decode
from sqlforge.tree.nodefuncs import expr_type

QUERIES = [q for q in corpus().queries if q.refused is None]


@pytest.fixture(scope="module")
def runs(suite: Suite) -> dict[str, Run]:
    todo = [q for q in QUERIES if not q.requires - suite.features]
    return suite.run({q.id: (q.transformed, q.path) for q in todo if q.transformed})


@pytest.mark.parametrize("query", QUERIES, ids=lambda q: q.id)
def test_named_types_fetched(query: Query, suite: Suite, runs: dict[str, Run]) -> None:
    skip_unless(query, suite.features)
    unfetched = runs[query.id].unfetched
    assert not unfetched, f"types named, not fetched: {sorted(unfetched)}"


def test_tree_types(suite: Suite) -> None:
    """a tree's types: each expression's (PostgreSQL's exprType), a set operation's
    columns' (colTypes); ARRAY(SELECT ...) names its array type nowhere in the node"""
    sql = "SELECT 1::int8 AS a, 'x'::text AS b UNION SELECT 2, NULL"
    tree = decode(suite.db.tree(sql) or "")
    assert {20, 25} <= tree_types(tree)
    assert [expr_type(t.expr) for t in tree.targetList or ()] == [20, 25]
    tree = decode(suite.db.tree("SELECT ARRAY(SELECT 1) AS a") or "")
    assert [expr_type(t.expr) for t in tree.targetList or ()] == [None]
