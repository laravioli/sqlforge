"""Specific: the Fetcher's trees (introspection/fetch.py), on specific/extension_tree.sql."""

from __future__ import annotations

import asyncio
from urllib.parse import urlsplit

import pytest
from support.corpus import CATALOG, specific, statements
from support.suite import Suite

from sqlforge.errors import IntrospectionError
from sqlforge.introspection import fetch
from sqlforge.introspection.fetch import Fetcher

QUERIES = [q for q in specific("extension_tree")]
HARNESS = statements(CATALOG)
NO_QUERY = {"insert_nothing", "set_work_mem", "explain"}


def test_each_statements_tree(suite: Suite) -> None:
    """each statement gets the extension's tree, in order; none for one that is no query"""
    todo = [q.transformed for q in QUERIES if q.transformed is not None]
    _, prepared = asyncio.run(Fetcher.fetch(suite.dsn, todo))
    for q, p in zip(QUERIES, prepared, strict=True):
        assert p.tree == suite.db.tree(q.text), q.name
        assert (p.tree is None) == (q.name in NO_QUERY), q.name


def test_unsupported_version(suite: Suite, monkeypatch: pytest.MonkeyPatch) -> None:
    """a server of a major sqlforge doesn't read stops it, naming both versions"""
    monkeypatch.setattr(fetch, "SUPPORTED_MAJORS", frozenset({17}))
    with pytest.raises(
        IntrospectionError,
        match=r"^sqlforge supports versions 17; the server is PostgreSQL \d+$",
    ):
        asyncio.run(Fetcher.fetch(suite.dsn, []))


def test_without_the_extension(suite: Suite, request: pytest.FixtureRequest) -> None:
    """a database without the extension stops sqlforge, saying how to install it"""
    if request.config.getoption("dsn"):
        pytest.skip("creates a database: the throwaway container only")
    other = urlsplit(suite.dsn)._replace(path="/sqlforge_tests_without_tree").geturl()
    suite.db.execute(HARNESS["drop_database_without_tree"])
    suite.db.execute(HARNESS["create_database_without_tree"])
    try:
        with pytest.raises(IntrospectionError, match="CREATE EXTENSION sqlforge_tree"):
            asyncio.run(Fetcher.fetch(other, []))
    finally:
        suite.db.execute(HARNESS["drop_database_without_tree"])
