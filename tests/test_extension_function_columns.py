"""Specific: the columns' types of a function in FROM in the extension's trees (pgext/),
in its funccoltypes, on specific/extension_function_columns.sql and every corpus
statement with one."""

from __future__ import annotations

from collections.abc import Iterator

import asyncpg
import pytest
from support.corpus import CATALOG, corpus, specific, statements
from support.db import Db
from support.suite import Suite
from test_extension_setop_casts import comparable, regtype
from test_extension_tree import printed

from sqlforge.tree import decode
from sqlforge.tree._reader import parse
from sqlforge.tree.enums import RTEKind
from sqlforge.tree.nodes import Node, Query, RangeTblEntry, Var

SQL = {q.name: q.text for q in specific("extension_function_columns")}
HARNESS = statements(CATALOG)
INT8 = 20
DROPPED = "dropped"
# each statement's functions in FROM: each function's columns, a column's name and type
# (a dropped attribute's place, its name empty in the tree)
COLUMNS: dict[str, set[tuple[tuple[str, ...], ...]]] = {
    "scalar": {(("g integer",),)},
    "polymorphic_scalar": {(("u text",),)},
    "row_type": {(("a integer", "dropped integer", "b text"),)},
    "domain_over_row": {(("a integer", "dropped integer", "b text"),)},
    "table_rows": {(("id integer", "j jsonb", "arr integer[]"),)},
    "out_parameters": {(("k integer", "v boolean"),)},
    "returns_table": {(("id integer", "flag boolean"),)},
    "built_in_out": {(("key text", "value jsonb"),)},
    "polymorphic_out": {(("y numeric", "z integer"),)},
    "column_definition_list": {(("a integer", "b text"),)},
    "rows_from": {(("generate_series integer",), ("key text", "value jsonb"))},
    "several_unnest": {(("unnest integer",), ("unnest text",))},
    "ordinality": {(("g integer",),)},
    "not_a_set": {(("l text",),)},
    "expression": {(("c integer",),)},
    "constant": {(("x integer",),)},
    "in_sublink": {(("g integer",),)},
    "in_with_query": {(("g integer",),)},
    "in_view": {(("g integer",),)},
    "in_set_operation": {(("g integer",),)},
    "dropped_unread": {(("a integer", "dropped integer", "b text"),)},
}
# a statement reading one FROM item, read again as SELECT * FROM that item: the columns the
# prepare gives are the item's, as the parser expands them
ONE_ITEM = "SELECT 1 AS one FROM "


@pytest.fixture(scope="module")
def db(suite: Suite) -> Db:
    return suite.db


@pytest.mark.parametrize("name", SQL)
def test_columns(db: Db, name: str) -> None:
    """each function's columns, their names and types"""
    tree = decode(db.tree(SQL[name]) or "")
    found = {described(db, rte) for rte in items(tree)}
    assert found == COLUMNS[name]


@pytest.mark.parametrize("name", [n for n, q in SQL.items() if q.startswith(ONE_ITEM)])
def test_columns_as_prepared(db: Db, name: str) -> None:
    """the types the prepare gives SELECT * FROM the item, its dropped attributes left out,
    the ordinality last"""
    sql = SQL[name]
    star = "SELECT * FROM " + sql.removeprefix(ONE_ITEM)
    prepared = [a.type.oid for a in db.run(db.conn.prepare(star)).get_attributes()]
    (rte,) = items(decode(db.tree(sql) or ""))
    names = iter(rte.eref.colnames or ())
    written = [
        t
        for f in rte.functions or ()
        for t in f.funccoltypes or ()
        if next(names) != ""
    ]
    assert prepared == written + [INT8] * bool(rte.funcordinality)


def test_dropped_column_unread(db: Db) -> None:
    """no Var reads a dropped attribute's place: its name in the item is empty, p.*
    leaves it out (expandRTE without the dropped ones), and a whole-row Var is
    attribute 0"""
    tree = decode(db.tree(SQL["dropped_unread"]) or "")
    (cte,) = tree.cteList or ()
    query = cte.ctequery
    read = {n.varattno for n in nodes(query, descend=False) if isinstance(n, Var)}
    assert read == {0, 1, 3}


def items(tree: Query) -> Iterator[RangeTblEntry]:
    """every function in FROM in the tree"""
    for node in nodes(tree, descend=True):
        if isinstance(node, RangeTblEntry) and node.rtekind == RTEKind.RTE_FUNCTION:
            yield node


def described(db: Db, rte: RangeTblEntry) -> tuple[tuple[str, ...], ...]:
    """an item's functions, each one's columns described"""
    names = iter(rte.eref.colnames or ())
    out = []
    for f in rte.functions or ():
        columns = []
        for t in f.funccoltypes or ():
            name = next(names) or DROPPED
            columns.append(f"{name} {regtype(db, t)}")
        out.append(tuple(columns))
    return tuple(out)


@pytest.fixture(scope="module")
def corpus_trees(suite: Suite) -> dict[str, tuple[str, str]]:
    """each corpus statement with a function in FROM: its tree, and PostgreSQL's print"""
    db = suite.db
    out: dict[str, tuple[str, str]] = {}
    for q in corpus().queries:
        if (
            q.refused is not None
            or q.transformed is None
            or q.requires - suite.features
        ):
            continue
        if q.path:
            db.execute(f"SET search_path = {', '.join(q.path)}")
        try:
            tree = db.tree(q.text)
            if tree is not None and "RANGETBLFUNCTION" in tree:
                out[q.id] = (tree, printed(db, q.text))
        except asyncpg.PostgresError:  # refused at prepare: no tree
            pass
        finally:
            if q.path:
                db.execute(HARNESS["reset_search_path"])
    return out


def test_tree_is_the_prepares(corpus_trees: dict[str, tuple[str, str]]) -> None:
    """the tree is the query the prepare keeps, the column types the extension writes
    left out where PostgreSQL wrote none (no column definition list)"""
    wrong = [
        qid
        for qid, (tree, dump) in corpus_trees.items()
        if comparable(parse(tree)) != comparable(parse(dump[1:-1]))
    ]
    assert len(corpus_trees) > 200 and not wrong, wrong


def test_columns_typed(corpus_trees: dict[str, tuple[str, str]]) -> None:
    """every column a function in FROM gives is read as the type the extension wrote: each
    Var on it, at its own query or one under it"""
    wrong: list[str] = []
    for qid, (text, _) in corpus_trees.items():
        wrong += [f"{qid}: {w}" for w in mistyped(decode(text), ())]
    assert not wrong, wrong


def mistyped(query: Query, outer: tuple[Query, ...]) -> Iterator[str]:
    """the Vars on a function's column of another type than the extension's, in query and
    the queries under it; outer, the queries around it, the nearest first"""
    levels = (query, *outer)
    for node in nodes(query, descend=False):
        match node:
            case Query() if node is not query:
                yield from mistyped(node, levels)
            case Var(varno=n, varattno=a, varlevelsup=up, vartype=t) if n > 0 and a > 0:
                rte = (levels[up].rtable or ())[n - 1]
                if rte.rtekind != RTEKind.RTE_FUNCTION:
                    continue
                types = [o for f in rte.functions or () for o in f.funccoltypes or ()]
                want = INT8 if a == len(types) + 1 else types[a - 1]
                if t != want:
                    yield f"Var {n}.{a} is {t}, the extension wrote {want}"
            case _:
                pass


def nodes(top: Node, *, descend: bool) -> Iterator[Node]:
    """top's nodes; the queries under it yielded but not entered, unless descend"""
    stack: list[object] = [top]
    while stack:
        n = stack.pop()
        if isinstance(n, tuple):
            stack.extend(n)
        elif isinstance(n, Node):
            yield n
            if descend or n is top or not isinstance(n, Query):
                stack.extend(getattr(n, a) for a in n.__struct_fields__)
