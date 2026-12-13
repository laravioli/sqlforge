"""General: sqlforge's rewrite of every query, :name to $n and back."""

from __future__ import annotations

import pytest
from pglast.parser import scan
from support.corpus import Query, corpus

QUERIES = corpus().queries


def written_back(text: str, params: dict[str, int]) -> str:
    names = {n: name for name, n in params.items()}
    out, copied = [], 0
    for token in scan(text):
        if token.name == "PARAM":
            n = int(text[token.start + 1 : token.end + 1])  # a token's end is inclusive
            out.append(f"{text[copied : token.start]}:{names[n]}")
            copied = token.end + 1
    return "".join(out) + text[copied:]


@pytest.mark.parametrize("query", QUERIES, ids=lambda q: q.id)
def test_rewrite(query: Query) -> None:
    if query.refused == "rewrite":
        assert query.rewrite_error is not None, "the rewrite accepts it"
        return
    assert query.transformed is not None, (
        f"the rewrite refuses it: {query.rewrite_error}"
    )
    params = query.transformed.params
    assert sorted(params.values()) == list(range(1, len(params) + 1)), params
    assert written_back(query.text, params) == query.sql.text
