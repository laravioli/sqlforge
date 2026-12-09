from __future__ import annotations

from collections.abc import Iterator
from typing import Literal, TypeIs

from pglast import ast
from sqlglot import exp
from sqlglot.optimizer.simplify import extract_date

BOOLEAN_EXPRESSIONS = (exp.Predicate, exp.Connector, exp.Boolean, exp.Not, exp.Escape)
COMPARISON_PREDICATES = (exp.EQ, exp.NEQ, exp.GT, exp.GTE, exp.LT, exp.LTE)
STRICT_BINARY_PREDICATES = (
    exp.Like,  # LIKE, ~~, NOT LIKE (negate=True)
    exp.ILike,  # ILIKE, ~~*
    exp.SimilarTo,
    exp.RegexpLike,  # ~
    exp.RegexpILike,  # ~*
    exp.ArrayContainsAll,  # @>  (arrays, jsonb, ranges)
    exp.ArrayContainedBy,  # <@
    exp.ArrayOverlaps,  # &&
    exp.JSONBContains,
    exp.JSONBContainsTopKey,  # ?
    exp.JSONBContainsAnyTopKeys,  # ?|
    exp.JSONBContainsAllTopKeys,  # ?&
)

STRICT_BINARY_OPERATORS = (
    exp.Add,
    exp.Sub,
    exp.Mul,
    exp.Div,
    exp.Mod,
    exp.IntDiv,
    exp.Pow,
    exp.BitwiseAnd,
    exp.BitwiseOr,
    exp.BitwiseXor,
    exp.BitwiseLeftShift,
    exp.BitwiseRightShift,
)
type Comparison = exp.EQ | exp.NEQ | exp.GT | exp.GTE | exp.LT | exp.LTE
type StrictBinaryPredicate = (
    exp.Like
    | exp.ILike
    | exp.SimilarTo
    | exp.RegexpLike
    | exp.RegexpILike
    | exp.ArrayContainsAll
    | exp.ArrayContainedBy
    | exp.ArrayOverlaps
    | exp.JSONBContains
    | exp.JSONBContainsTopKey
    | exp.JSONBContainsAnyTopKeys
    | exp.JSONBContainsAllTopKeys
)


def is_non_null_constant(expression: exp.Expr) -> bool:
    while isinstance(expression, (exp.Neg, exp.Paren)):
        expression = expression.this
    if isinstance(expression, (exp.Literal, exp.Boolean)):
        return True
    if isinstance(expression, exp.Interval):
        return is_non_null_constant(expression.this)
    return extract_date(expression) is not None


def is_boolean_expr(expression: exp.Expr):
    # TODO: add a check that user defined function doesn't override this
    return isinstance(expression, BOOLEAN_EXPRESSIONS)


def is_comparison(
    expression: exp.Expr,
) -> TypeIs[Comparison]:
    return isinstance(expression, COMPARISON_PREDICATES)


def is_strict_binary_predicate(expression: exp.Expr) -> TypeIs[StrictBinaryPredicate]:
    return isinstance(expression, STRICT_BINARY_PREDICATES)


def is_subquery_predicate(
    expression: exp.Expr,
) -> TypeIs[exp.Any | exp.All | exp.Exists | exp.In]:
    return isinstance(expression, (exp.Any, exp.All, exp.Exists, exp.In))


def is_true(expression: exp.Expr) -> bool:
    return type(expression) is exp.Boolean and expression.this


def is_row(expression: exp.Expr) -> bool:
    return (
        isinstance(expression, exp.Tuple)
        or isinstance(expression, exp.Anonymous)
        and isinstance(expression.this, str)
        and expression.this.lower() == "row"
    )


def is_cast_row(e: exp.Expr) -> bool:
    e = e.unnest()
    if not isinstance(e, exp.Cast):
        return False
    while isinstance(e, exp.Cast):
        e = e.this.unnest()
    return is_row(e)


def is_empty_value(e: exp.Expr) -> bool:
    """NULL, '{}' or ARRAY[]: holds no composite value"""
    e = e.this if isinstance(e, exp.Cast) else e
    return (
        isinstance(e, exp.Null)
        or (isinstance(e, exp.Literal) and e.this == "{}")
        or (isinstance(e, exp.Array) and not e.expressions)
    )


def is_join_group(node: exp.Expr) -> bool:
    return isinstance(node, exp.Subquery) and not (
        node.alias or isinstance(node.this, exp.UNWRAPPED_QUERIES)
    )


def is_strict_binary_operator(e: exp.Expr) -> bool:
    return isinstance(e, STRICT_BINARY_OPERATORS)


def is_plain_aggregate(
    select: exp.Select, aggregates: frozenset[str] | None = None
) -> bool:
    group = select.args.get("group")
    if (
        group is not None
    ):  # GROUP BY () is one group, any other GROUP BY one row per group
        return all(
            isinstance(g, exp.Tuple) and not g.expressions for g in group.expressions
        )
    if select.args.get("having"):
        return True
    clauses = (
        *select.expressions,
        select.args.get("order"),
        select.args.get("distinct"),
        *(select.args.get("windows") or ()),
    )
    return any(
        not _is_window_call(f)
        and (
            isinstance(f, exp.AggFunc)
            or aggregates is None
            or f.name.lower() in aggregates
        )
        for clause in clauses
        if clause is not None
        for f in _own_calls(clause)
    )


def _own_calls(node: exp.Expr) -> Iterator[exp.Expr]:
    stack = [node]
    while stack:
        n = stack.pop()
        if isinstance(n, (exp.AggFunc, exp.Anonymous)) and not is_row(n):
            yield n
        stack.extend(c for c in n.iter_expressions() if not isinstance(c, exp.Query))


def _is_window_call(f: exp.Expr) -> bool:
    node = f.parent if isinstance(f.parent, exp.Filter) else f
    return isinstance(node.parent, exp.Window) and node.arg_key == "this"


def quantifier(e: exp.Expr) -> tuple[Literal["any", "all"], exp.Expr] | None:
    match e:
        case exp.Any(this=inner):
            return "any", inner.unnest()
        case exp.All(this=inner):
            return "all", inner.unnest()
        case exp.Anonymous() if e.name.upper() == "ALL" and len(e.expressions) == 1:
            return "all", (e.expressions[0]).unnest()
        case exp.Anonymous() if (
            e.name.upper() == "SOME" and len(e.expressions) == 1
        ):  # SOME is ANY
            return "any", (e.expressions[0]).unnest()
    return None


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
    stack: list = [node]
    while stack:
        n = stack.pop()
        if isinstance(n, tuple):
            stack.extend(n)
        elif isinstance(n, ast.Node):
            yield n
            if n is node or not isinstance(n, skip):
                stack.extend(getattr(n, a) for a in n if a not in _POSITIONS)
