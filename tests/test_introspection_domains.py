"""Specific: a domain's NOT NULL in TYPES (notnull), its own or a domain's it is over, on
schema domain_casts."""

from __future__ import annotations

import pytest
from support.suite import Suite

from sqlforge.introspection.stmt import TYPES


@pytest.fixture(scope="module")
def types(suite: Suite) -> dict[int, dict]:
    return {r["oid"]: dict(r) for r in suite.db.fetch(TYPES)}


@pytest.mark.parametrize(
    "name,notnull",
    [
        ("domain_casts.nn", True),
        ("domain_casts.over_nn", True),  # NOT NULL through nn
        ("domain_casts.checked", False),
        ("app.req_text", True),
        ("integer", False),  # not a domain
    ],
)
def test_domain_not_null(
    suite: Suite, types: dict[int, dict], name: str, notnull: bool
) -> None:
    """a domain is NOT NULL when it, or a domain it is over, is declared so"""
    oid = suite.db.fetchval("SELECT $1::text::regtype::oid", name)
    assert types[oid]["notnull"] is notnull
