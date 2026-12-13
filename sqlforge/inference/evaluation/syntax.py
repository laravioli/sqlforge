from __future__ import annotations

from collections.abc import Hashable, Iterator
from typing import Literal

from pglast import ast
from pglast.enums import SQLValueFunctionOp

# ╔══════════════════════════════════════╗
# ║          RULES                       ║
# ╚══════════════════════════════════════╝

# rewritten tree: an operator (OpExpr.opno) or a call (FuncExpr.funcid, Aggref.aggfnoid) is a
# routine of pg_catalog by OID: these are the routines the engine has a rule for, by name

# NULL when an operand is: a + b
STRICT_OPERATORS = frozenset(("+", "-", "*", "/", "%", "^", "&", "|", "<<", ">>"))
# the calls infer read as an operator: power(a, b) is a ^ b
OPERATOR_CALLS = {
    "power": "^",
    "pow": "^",
    "regexp_like": "~",
    "mod": "%",
    "div": "/",
    "like": "~~",
    "jsonb_contains": "@>",
}

COMPARISONS = frozenset(("=", "<>", "<", ">", "<=", ">="))
type Comparison = Literal["=", "<>", "<", ">", "<=", ">="]

# NULL when an operand is, true or false otherwise
STRICT_PREDICATES = frozenset(
    (
        "~~",  # LIKE
        "!~~",  # NOT LIKE
        "~~*",  # ILIKE
        "!~~*",  # NOT ILIKE
        "~",  # regular expression, SIMILAR TO
        "!~",
        "~*",
        "!~*",
        "@>",  # contains (arrays, jsonb, ranges)
        "<@",  # contained by
        "&&",  # overlaps
        "?",  # jsonb key
        "?|",
        "?&",
    )
)
type Quantifier = Literal["any", "all"]

# never NULL
NEVER_NULL_CALLS = frozenset(("count", "now"))
DATETIME = frozenset(
    (
        SQLValueFunctionOp.SVFOP_CURRENT_DATE,
        SQLValueFunctionOp.SVFOP_CURRENT_TIME,
        SQLValueFunctionOp.SVFOP_CURRENT_TIME_N,
        SQLValueFunctionOp.SVFOP_CURRENT_TIMESTAMP,
        SQLValueFunctionOp.SVFOP_CURRENT_TIMESTAMP_N,
        SQLValueFunctionOp.SVFOP_LOCALTIME,
        SQLValueFunctionOp.SVFOP_LOCALTIME_N,
        SQLValueFunctionOp.SVFOP_LOCALTIMESTAMP,
        SQLValueFunctionOp.SVFOP_LOCALTIMESTAMP_N,
    )
)
# a cast to these types gives NULL from an infinite timestamp
NULL_FROM_INFINITY = frozenset(("time", "timetz"))


def is_cast_row(e: ast.Node) -> bool:
    """ROW(...)::t, through any number of casts"""
    # goes with the rewritten tree: as written; whether a row has a type is a lookup
    # there, RowExpr.row_typeid (not record), under a RelabelType or a CoerceToDomain
    match e:
        case ast.TypeCast(arg=ast.RowExpr()):
            return True
        case ast.TypeCast(arg=ast.TypeCast() as inner):
            return is_cast_row(inner)
    return False


# ╔══════════════════════════════════════╗
# ║          AST                         ║
# ╚══════════════════════════════════════╝

_POSITIONS = frozenset(
    (
        "location",
        "list_start",
        "list_end",
        "rexpr_list_start",
        "rexpr_list_end",
        "stmt_location",
        "stmt_len",
    )
)


def walk(node: ast.Node, skip: type | tuple[type, ...] = ()) -> Iterator[ast.Node]:
    """node and every node under it; nothing under a node of type skip (but node itself)"""
    # goes with the rewritten tree: it walks pglast's nodes; the tree's reader walks its
    # own (parser/tree.py's walk on query_tree_ext)
    stack: list = [node]
    while stack:
        n = stack.pop()
        if isinstance(n, tuple):
            stack.extend(n)
        elif isinstance(n, ast.Node):
            yield n
            if n is node or not isinstance(n, skip):
                stack.extend(getattr(n, a) for a in n if a not in _POSITIONS)


def key(e: object) -> Hashable:
    """a hashable twin of e, the same for every writing of one expression (pglast's == is
    already structural and ignores positions, but its nodes are unhashable: no dict or set)"""
    # rewritten tree: on the tree's nodes: the notebook's structural
    # keys, the fields that are only positions (location, varnosyn, varnullingrels...)
    # left out
    match e:
        case ast.Node():
            return (
                type(e).__name__,
                *((a, key(getattr(e, a))) for a in e if a not in _POSITIONS),
            )
        case tuple() | list():
            return tuple(key(x) for x in e)
        case _:
            return e
