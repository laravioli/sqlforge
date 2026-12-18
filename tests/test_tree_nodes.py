"""General: every statement's tree reads, each node class as PostgreSQL 18 writes it."""

from __future__ import annotations

from collections.abc import Iterator
from typing import Any

import pytest
from support.corpus import CATALOG, Query, corpus, skip_unless, statements
from support.suite import Suite

from sqlforge.tree import decode, nodes
from sqlforge.tree._reader import parse
from sqlforge.tree.nodes import Node, RangeTblEntry

# each class of nodes.py by its label, the tag msgspec reads it by (test_tree_reader.py's
# classes are nodes too)
CLASSES = {
    c.__struct_config__.tag: c
    for c in Node.__subclasses__()
    if c.__module__ == nodes.__name__
}

QUERIES = [q for q in corpus().queries if q.refused is None]
HARNESS = statements(CATALOG)


@pytest.fixture(scope="module")
def texts(suite: Suite) -> dict[str, str | None]:
    """each statement's tree, as the extension writes it, on its file's search path"""
    out: dict[str, str | None] = {}
    for q in QUERIES:
        if q.requires - suite.features or q.transformed is None:
            continue
        if q.path:
            suite.db.execute(f"SET search_path = {', '.join(q.path)}")
        out[q.id] = suite.db.tree(q.text)
        if q.path:
            suite.db.execute(HARNESS["reset_search_path"])
    return out


@pytest.fixture(scope="module")
def trees(texts: dict[str, str | None]) -> dict[str, nodes.Query]:
    return {sid: decode(t) for sid, t in texts.items() if t is not None}


def walk(value: object) -> Iterator[Node]:
    """every node of a tree"""
    match value:
        case Node():
            yield value
            for f in value.__struct_fields__:
                yield from walk(getattr(value, f))
        case tuple():
            for v in value:
                yield from walk(v)


def written(value: Any) -> Iterator[dict[str, Any]]:
    """every node of a tree as the reader cuts it: a dict, its fields in the text's order"""
    match value:
        case dict():
            yield value
            for v in value.values():
                yield from written(v)
        case list():
            for v in value:
                yield from written(v)


@pytest.mark.parametrize("query", QUERIES, ids=lambda q: q.id)
def test_tree_reads(query: Query, suite: Suite, texts: dict[str, str | None]) -> None:
    """the statement's tree reads into nodes: a query's, or none for a statement that is
    no query"""
    skip_unless(query, suite.features)
    text = texts[query.id]
    if text is not None:
        assert isinstance(decode(text), nodes.Query)


def test_fields_as_written(texts: dict[str, str | None]) -> None:
    """each class declares the fields PostgreSQL writes, in its order; a range table
    entry, the fields of its kind"""
    wrong: dict[str, tuple[list[str], list[str]]] = {}
    for text in texts.values():
        if text is None:
            continue
        for node in written(parse(text)):
            cls = CLASSES[node["@"]]
            names = [f for f in node if f != "@"]
            declared = list(cls.__struct_fields__)
            # a range table entry: its kind's fields, declared after the common ones
            if cls is RangeTblEntry:
                names.sort()
                declared = sorted(f for f in declared if f in names)
            if names != declared:
                wrong[cls.__name__] = (names, declared)
    assert not wrong, wrong


def test_trees_hash(texts: dict[str, str | None]) -> None:
    """every tree can be a dict's key: two reads of a text are one key"""
    for text in texts.values():
        if text is not None:
            first, second = decode(text), decode(text)
            assert first == second and hash(first) == hash(second)


def test_same_expression_equal(trees: dict[str, nodes.Query]) -> None:
    """two writings of one expression are equal nodes, with one hash"""
    # SELECT s.c FROM (SELECT NULLIF(t.r, t.r) AS c FROM rv.t t) s WHERE s.c IS NOT NULL
    tree = trees["review/rv::e_nullif_self"]
    (args,) = [n.args for n in walk(tree) if isinstance(n, nodes.NullIfExpr)]
    assert args is not None
    left, right = args
    assert left is not right and left == right and hash(left) == hash(right)


def test_classes_met(trees: dict[str, nodes.Query]) -> None:
    """every class is some statement's: none is declared that no tree holds"""
    met = {type(n) for tree in trees.values() for n in walk(tree)}
    unmet = {c.__name__ for c in CLASSES.values()} - {c.__name__ for c in met}
    assert unmet == set(), sorted(unmet)
