from __future__ import annotations

from collections.abc import Hashable, Iterator
from typing import Literal

from sqlforge.tree.enums import SQLValueFunctionOp
from sqlforge.tree.nodes import CoerceToDomain, Node, RelabelType, RowExpr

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

UNKNOWN_OID = 705
BOOL_OID = 16
RECORD_OID = 2249


def is_cast_row(e: Node) -> bool:
    """ROW(...)::t: a row of a composite type, PostgreSQL's RowExpr of row_typeid t (record
    for an untyped ROW), maybe under a cast that runs nothing"""
    match e:
        case RowExpr(row_typeid=oid):
            return oid != RECORD_OID
        case RelabelType(arg=arg) | CoerceToDomain(arg=arg):
            return is_cast_row(arg)
    return False


# ╔══════════════════════════════════════╗
# ║          AST                         ║
# ╚══════════════════════════════════════╝

_POSITIONS = frozenset(
    (
        "location",
        "list_start",
        "list_end",
        "stmt_location",
        "stmt_len",
        "varnosyn",
        "varattnosyn",
        "varnullingrels",
    )
)


def walk(node: Node, skip: type | tuple[type, ...] = ()) -> Iterator[Node]:
    stack: list = [node]
    while stack:
        n = stack.pop()
        if isinstance(n, tuple):
            stack.extend(n)
        elif isinstance(n, Node):
            yield n
            if n is node or not isinstance(n, skip):
                stack.extend(
                    getattr(n, a) for a in n.__struct_fields__ if a not in _POSITIONS
                )


def key(e: object) -> Hashable:

    match e:
        case Node():
            return (
                type(e).__name__,
                *(
                    (a, key(getattr(e, a)))
                    for a in e.__struct_fields__
                    if a not in _POSITIONS
                ),
            )
        case tuple():
            return tuple(key(x) for x in e)
        case _:
            return e
