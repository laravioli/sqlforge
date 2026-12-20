"""Specific: the set operations' casts in the extension's trees (pgext/), on
specific/extension_setop_casts.sql and every corpus statement with a set operation."""

from __future__ import annotations

import re
from collections.abc import Iterator
from typing import Any, cast

import asyncpg
import pytest
from support.corpus import CATALOG, corpus, specific, statements
from support.db import Db
from support.suite import Suite
from test_extension_tree import printed

from sqlforge.tree import decode
from sqlforge.tree._reader import parse
from sqlforge.tree.nodefuncs import expr_type, walk
from sqlforge.tree.nodes import (
    ArrayCoerceExpr,
    Const,
    ConvertRowtypeExpr,
    Expr,
    FuncExpr,
    Query,
    RangeTblRef,
    RelabelType,
    SetOperationStmt,
    Var,
)

SQL = {q.name: q.text for q in specific("extension_setop_casts")}
HARNESS = statements(CATALOG)
SET_OPERATION = re.compile(r"\b(UNION|INTERSECT|EXCEPT)\b", re.IGNORECASE)

G = "FuncExpr setop_casts.g(setop_casts.e1) over"
E1 = "Const setop_casts.e1"
E2 = "Const setop_casts.e2"
CODE = "RelabelType text over Var 1.1 setop_casts.code"
# each statement's set operations, as their arms' columns (lcasts, rcasts) as the planner
# reads them: the column (a Var's varno.varattno and type, a constant's type) under its
# casts (each one's class and type, a call's function)
CASTS: dict[str, set[tuple[tuple[str, ...], tuple[str, ...]]]] = {
    "user_cast": {((E2,), (f"{G} {E1}",))},
    "user_cast_rows": {
        (
            ("Var 1.1 setop_casts.small",),
            ("FuncExpr setop_casts.f(setop_casts.big) over Var 2.1 setop_casts.big",),
        )
    },
    "built_in_cast": {
        (("FuncExpr int8(integer) over Const integer",), ("Var 2.1 bigint",))
    },
    "domain": {((CODE,), ("Const text",))},
    "both_arms": {((CODE,), ("Const text",))},
    "child_row": {
        (
            ("ConvertRowtypeExpr setop_casts.parent over Var 1.1 setop_casts.child",),
            ("Var 2.1 setop_casts.parent",),
        )
    },
    "arrays": {
        (("ArrayCoerceExpr bigint[] over Var 1.1 integer[]",), ("Var 2.1 bigint[]",))
    },
    "array_subquery_arm": {(("Var 1.1 integer[]",), ("Var 2.1 integer[]",))},
    "per_column": {(("Const integer", E2), ("Const integer", f"{G} {E1}"))},
    "nested": {((f"{G} Var 0.1 setop_casts.e1",), (E2,)), ((E1,), (E1,))},
    "in_with_query": {((E2,), (f"{G} {E1}",))},
    "in_sublink": {((E2,), (f"{G} {E1}",))},
    "in_view": {((E2,), (f"{G} {E1}",))},
    "no_columns": {((), ())},
    "same_types": {(("Const integer",), ("Const integer",))},
}


@pytest.fixture(scope="module")
def db(suite: Suite) -> Db:
    return suite.db


@pytest.mark.parametrize("name", SQL)
def test_casts(db: Db, name: str) -> None:
    """each set operation's arms as the planner reads them, column by column"""
    tree = decode(db.tree(SQL[name]) or "")
    found = {
        (described(db, op.lcasts), described(db, op.rcasts))
        for op in walk(tree)
        if isinstance(op, SetOperationStmt)
    }
    assert found == CASTS[name]


def described(db: Db, columns: tuple[Expr, ...] | None) -> tuple[str, ...]:
    """an arm's columns, each described"""
    return tuple(description(db, c) for c in columns or ())


def description(db: Db, node: Expr) -> str:
    """an arm's column: the column itself (a Var's varno.varattno and type, a constant's
    type) under each cast on it (its class and type, a call's function)"""
    match node:
        case Var(varno=n, varattno=a, vartype=t):
            return f"Var {n}.{a} {regtype(db, t)}"
        case Const(consttype=t):
            return f"Const {regtype(db, t)}"
        case FuncExpr(funcid=f, args=(arg, *_)):
            fn = db.fetchval("SELECT $1::oid::regprocedure::text", f)
            return f"FuncExpr {fn} over {description(db, arg)}"
        case (
            RelabelType(arg=arg, resulttype=t)
            | ConvertRowtypeExpr(arg=arg, resulttype=t)
            | ArrayCoerceExpr(arg=arg, resulttype=t)
        ):
            return f"{type(node).__name__} {regtype(db, t)} over {description(db, arg)}"
    return repr(node)


def regtype(db: Db, oid: int) -> str:
    """a type as PostgreSQL names it"""
    return db.fetchval("SELECT $1::oid::regtype::text", oid)


def arm_input(node: Expr) -> Expr:
    """the arm's column under the casts on it: a Var or a constant"""
    match node:
        case (
            FuncExpr(args=(arg, *_))
            | RelabelType(arg=arg)
            | ConvertRowtypeExpr(arg=arg)
            | ArrayCoerceExpr(arg=arg)
        ):
            return arm_input(arg)
    return node


@pytest.fixture(scope="module")
def corpus_trees(suite: Suite) -> dict[str, tuple[str, str]]:
    """each corpus statement with a set operation: the extension's tree, and PostgreSQL's
    print of the queries its prepare keeps"""
    db = suite.db
    out: dict[str, tuple[str, str]] = {}
    for q in corpus().queries:
        if (
            q.refused is not None
            or q.transformed is None
            or q.requires - suite.features
        ):
            continue
        if not SET_OPERATION.search(q.text):
            continue
        if q.path:
            db.execute(f"SET search_path = {', '.join(q.path)}")
        try:
            tree = db.tree(q.text)
            if tree is not None and "{EXTENSIBLENODE " in tree:
                out[q.id] = (tree, printed(db, q.text))
        except asyncpg.PostgresError:  # refused at prepare: no tree
            pass
        finally:
            if q.path:
                db.execute(HARNESS["reset_search_path"])
    return out


def test_tree_is_the_prepares(corpus_trees: dict[str, tuple[str, str]]) -> None:
    """the tree is the very query the prepare keeps, the casts added: without them, the
    query PostgreSQL prints (its list of one query, read inside its parentheses)"""
    wrong = [
        qid
        for qid, (tree, dump) in corpus_trees.items()
        if comparable(parse(tree)) != comparable(parse(dump[1:-1]))
    ]
    assert len(corpus_trees) > 150 and not wrong, wrong


def comparable(value: Any) -> Any:
    """a parsed tree without the extension's casts, and without opfuncid: the prepare
    fills an operator's function from its opno after the print (CompleteCachedPlan,
    findings H.44), where the rewriter left 0 (a recursive WITH's SEARCH and CYCLE)"""
    match value:
        case dict():
            return {
                k: comparable(v)
                for k, v in value.items()
                if k not in ("lcasts", "rcasts", "opfuncid")
            }
        case list():
            return [comparable(v) for v in value]
    return value


def test_casts_typed(corpus_trees: dict[str, tuple[str, str]]) -> None:
    """every set operation: one expression per column for each arm, of the column's
    type, over the arm's column as the planner reads it, cast only where its type isn't
    the column's"""
    wrong: list[str] = []
    for qid, (text, _) in corpus_trees.items():
        for query in walk(decode(text)):
            if isinstance(query, Query) and query.setOperations is not None:
                wrong += [f"{qid}: {w}" for w in mistyped(query, query.setOperations)]
    assert not wrong, wrong


def mistyped(query: Query, op: SetOperationStmt) -> Iterator[str]:
    """each arm column of op and its nested set operations that isn't as the planner
    reads it: (varno, the column's type, its constant) for each column of an arm"""
    for arm, columns in ((op.larg, op.lcasts), (op.rarg, op.rcasts)):
        match arm:
            # a nested set operation's output, Vars of varno 0
            case SetOperationStmt(colTypes=types):
                inputs = [(0, t, None) for t in types or ()]
                yield from mistyped(query, arm)
            # a leaf's column, its constant itself when it is one
            case RangeTblRef(rtindex=n):
                leaf = cast(Query, (query.rtable or ())[n - 1].subquery)
                inputs = [
                    (
                        n,
                        expr_type(e.expr),
                        e.expr if isinstance(e.expr, Const) else None,
                    )
                    for e in leaf.targetList or ()
                    if not e.resjunk
                ]
        rows = zip(columns or (), inputs, op.colTypes or (), strict=True)
        for i, (column, (varno, source, constant), target) in enumerate(rows, 1):
            value = arm_input(column)
            match value:
                # source None: an ARRAY(SELECT ...) column, whose type expr_type leaves
                # to the catalog
                case Var(varno=v, varattno=a, vartype=t) if (
                    constant is None and (v, a) == (varno, i) and source in (None, t)
                ):
                    pass
                # a constant relabelled in place keeps its value (applyRelabelType)
                case Const(constvalue=x) if (
                    constant is not None and x == constant.constvalue
                ):
                    pass
                case _:
                    yield f"column {i}: {value} for an arm column of type {source}"
            if expr_type(column) != target:
                yield f"column {i}: {column} not of the column's type {target}"
            # of the column's type already: no cast, a collation relabel at most
            if source == target and not (
                column is value or isinstance(column, RelabelType)
            ):
                yield f"column {i}: {column} cast to its own type {target}"
