"""Specific: expr_type (sqlforge/tree/nodefuncs.py), each node's type against PostgreSQL's,
on specific/tree_nodefuncs.sql."""

from __future__ import annotations

from dataclasses import dataclass

import pytest
from support.corpus import CATALOG, Query, skip_unless, specific, statements
from support.db import TREE
from support.suite import Suite

from sqlforge.tree import decode, nodes
from sqlforge.tree.enums import CmdType, SubLinkType
from sqlforge.tree.nodefuncs import expr_type, walk
from sqlforge.tree.nodes import (
    Alias,
    CaseTestExpr,
    CaseWhen,
    CommonTableExpr,
    CTECycleClause,
    CTESearchClause,
    CurrentOfExpr,
    FieldStore,
    FromExpr,
    GroupingSet,
    InferenceElem,
    JoinExpr,
    JsonBehavior,
    JsonFormat,
    JsonReturning,
    JsonTablePath,
    JsonTablePathScan,
    JsonTableSiblingJoin,
    JsonValueExpr,
    MergeAction,
    NamedArgExpr,
    NextValueExpr,
    Node,
    OnConflictExpr,
    RangeTblEntry,
    RangeTblFunction,
    RangeTblRef,
    RowMarkClause,
    RTEPermissionInfo,
    SetOperationStmt,
    SortGroupClause,
    SubLink,
    TableFunc,
    TableSampleClause,
    TargetEntry,
    WindowClause,
    WithCheckOption,
)

STATEMENTS = specific("tree_nodefuncs")
HARNESS = statements(CATALOG)

# the nodes never at a column's top, every one of their class in the statement: the type
# PostgreSQL's exprType gives them, by name, or None (README.md says why each)
NESTED: list[tuple[str, type[Node], str | None]] = [
    ("calls", NamedArgExpr, "double precision"),
    ("casts", CaseTestExpr, "integer"),
    ("conditionals", CaseTestExpr, "bigint"),
    ("json", JsonValueExpr, "json"),
    ("json_behavior_default", JsonBehavior, "bigint"),
    ("json_behavior_null", JsonBehavior, "integer"),
    ("json_behavior_error", JsonBehavior, None),
    ("insert_identity", NextValueExpr, "integer"),
    ("insert_on_conflict", InferenceElem, "integer"),
    ("update_field", FieldStore, "tree_nodefuncs.pair"),
    ("update_multiexpr", SubLink, "record"),
    ("delete_current_of", CurrentOfExpr, "boolean"),
]

# nodes.py's classes exprType has no case for: no expression
NO_EXPRESSION: set[type[Node]] = {
    Alias,
    CaseWhen,
    CommonTableExpr,
    CTECycleClause,
    CTESearchClause,
    FromExpr,
    GroupingSet,
    JoinExpr,
    JsonFormat,
    JsonReturning,
    JsonTablePath,
    JsonTablePathScan,
    JsonTableSiblingJoin,
    MergeAction,
    OnConflictExpr,
    nodes.Query,
    RangeTblEntry,
    RangeTblFunction,
    RangeTblRef,
    RowMarkClause,
    RTEPermissionInfo,
    SetOperationStmt,
    SortGroupClause,
    TableFunc,
    TableSampleClause,
    TargetEntry,
    WindowClause,
    WithCheckOption,
}


@dataclass(frozen=True)
class Prepared:
    """a statement's tree, and its result columns' types as PostgreSQL gives them"""

    tree: nodes.Query
    types: tuple[int, ...]


@pytest.fixture(scope="module")
def prepared(suite: Suite) -> dict[str, Prepared]:
    """each statement the server has the features of, prepared once"""
    db = suite.db
    out: dict[str, Prepared] = {}
    for q in STATEMENTS:
        if q.requires - suite.features:
            continue
        # asyncpg closes the statement once its object is gone: held while read
        statement = db.run(db.conn.prepare(q.text))
        tree = decode(db.fetchval(TREE, statement.get_name()))
        types = db.fetchval(HARNESS["result_types"], statement.get_name()) or []
        out[q.name] = Prepared(tree, tuple(types))
    return out


def columns(tree: nodes.Query) -> list[TargetEntry]:
    """the result's columns: the select list's, a DML statement's RETURNING's"""
    select = tree.commandType == CmdType.CMD_SELECT
    found = tree.targetList if select else tree.returningList
    return [te for te in found or () if not te.resjunk]


@pytest.mark.parametrize("query", STATEMENTS, ids=lambda q: q.name)
def test_result_types(
    query: Query, suite: Suite, prepared: dict[str, Prepared]
) -> None:
    """each result column: the node its name says at its top, of the type PostgreSQL
    gives the column"""
    skip_unless(query, suite.features)
    p = prepared[query.name]
    cols = columns(p.tree)
    assert len(cols) == len(p.types)
    for te, pg in zip(cols, p.types, strict=True):
        assert type(te.expr).__name__.lower() == (te.resname or "").split("_")[0]
        match te.expr:
            # its array type is the catalog's, pg_type.typarray
            case SubLink(subLinkType=SubLinkType.ARRAY_SUBLINK):
                assert expr_type(te.expr) is None, te.resname
            case _:
                assert expr_type(te.expr) == pg, te.resname


@pytest.mark.parametrize(
    ("name", "kind", "type_name"),
    NESTED,
    ids=[f"{name}-{kind.__name__}" for name, kind, _ in NESTED],
)
def test_nested_types(
    name: str,
    kind: type[Node],
    type_name: str | None,
    suite: Suite,
    prepared: dict[str, Prepared],
) -> None:
    """every node of kind in the statement: of the type PostgreSQL gives it"""
    found = [n for n in walk(prepared[name].tree) if isinstance(n, kind)]
    assert found, f"no {kind.__name__} in {name}"
    want = (
        None if type_name is None else suite.db.fetchval(HARNESS["type_oid"], type_name)
    )
    assert [expr_type(n) for n in found] == [want] * len(found)


def test_every_class(suite: Suite, prepared: dict[str, Prepared]) -> None:
    """every class of nodes.py: its type checked above, or no expression, of no type"""
    suite.require({"pg18"})
    checked = {type(te.expr) for p in prepared.values() for te in columns(p.tree)}
    checked |= {kind for _, kind, _ in NESTED}
    classes = {
        c
        for c in vars(nodes).values()
        if isinstance(c, type) and issubclass(c, Node) and c is not Node
    }
    assert checked == classes - NO_EXPRESSION
    others = [
        n for p in prepared.values() for n in walk(p.tree) if type(n) in NO_EXPRESSION
    ]
    assert others and all(expr_type(n) is None for n in others)
