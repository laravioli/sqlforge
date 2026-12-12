from __future__ import annotations

from collections.abc import Hashable, Iterator
from typing import Literal

from pglast import ast
from pglast.enums import A_Expr_Kind, GroupingSetKind, SQLValueFunctionOp, SubLinkType

# ╔══════════════════════════════════════╗
# ║          VALUE                       ║
# ╚══════════════════════════════════════╝

NULL = ast.A_Const(isnull=True)


def is_empty_value(e: ast.Node) -> bool:
    """NULL, '{}' or ARRAY[]: holds no composite value"""
    value = e.arg if isinstance(e, ast.TypeCast) else e
    match value:
        case ast.A_Const(isnull=True) | ast.A_Const(val=ast.String(sval="{}")):
            return True
        case ast.A_ArrayExpr(elements=items):
            return not items
    return False


# ╔══════════════════════════════════════╗
# ║          OPERATOR                    ║
# ╚══════════════════════════════════════╝

STRICT_OPERATORS = frozenset(("+", "-", "*", "/", "%", "^", "&", "|", "<<", ">>"))
OPERATOR_CALLS = {
    "power": "^",
    "pow": "^",
    "regexp_like": "~",
    "mod": "%",
    "div": "/",
    "like": "~~",
    "jsonb_contains": "@>",
}


def operator(e: ast.Node) -> str | None:
    """
    the built-in operator e computes: a = b written with an unqualified operator, or a call
    infer read as one (power(a, b) is a ^ b)
    """
    match e:
        case ast.A_Expr(
            kind=A_Expr_Kind.AEXPR_OP,
            name=(ast.String(sval=op),),
            lexpr=ast.Node(),
            rexpr=ast.Node(),
        ):
            return op
        case ast.FuncCall(args=(_, _)) if (name := _builtin_call(e)) is not None:
            return OPERATOR_CALLS.get(name)
    return None


def is_strict_binary_operator(e: ast.Node) -> bool:
    return operator(e) in STRICT_OPERATORS


# ╔══════════════════════════════════════╗
# ║          PREDICATE                   ║
# ╚══════════════════════════════════════╝

COMPARISONS = frozenset(("=", "<>", "<", ">", "<=", ">="))
type Comparison = Literal["=", "<>", "<", ">", "<=", ">="]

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
_PREDICATE_KINDS = frozenset(
    (
        A_Expr_Kind.AEXPR_OP_ANY,
        A_Expr_Kind.AEXPR_OP_ALL,
        A_Expr_Kind.AEXPR_DISTINCT,
        A_Expr_Kind.AEXPR_NOT_DISTINCT,
        A_Expr_Kind.AEXPR_IN,
        A_Expr_Kind.AEXPR_LIKE,
        A_Expr_Kind.AEXPR_ILIKE,
        A_Expr_Kind.AEXPR_SIMILAR,
        A_Expr_Kind.AEXPR_BETWEEN,
        A_Expr_Kind.AEXPR_NOT_BETWEEN,
        A_Expr_Kind.AEXPR_BETWEEN_SYM,
        A_Expr_Kind.AEXPR_NOT_BETWEEN_SYM,
    )
)
_LIKE_KINDS = (
    A_Expr_Kind.AEXPR_LIKE,
    A_Expr_Kind.AEXPR_ILIKE,
    A_Expr_Kind.AEXPR_SIMILAR,
)
BETWEEN_KINDS = (
    A_Expr_Kind.AEXPR_BETWEEN,
    A_Expr_Kind.AEXPR_NOT_BETWEEN,
    A_Expr_Kind.AEXPR_BETWEEN_SYM,
    A_Expr_Kind.AEXPR_NOT_BETWEEN_SYM,
)

ARRAY_QUANTIFIERS: dict[A_Expr_Kind, Quantifier] = {
    A_Expr_Kind.AEXPR_OP_ANY: "any",
    A_Expr_Kind.AEXPR_OP_ALL: "all",
}
SUBQUERY_QUANTIFIERS: dict[SubLinkType, Quantifier] = {
    SubLinkType.ANY_SUBLINK: "any",
    SubLinkType.ALL_SUBLINK: "all",
}
type Quantifier = Literal["any", "all"]


def is_boolean_expr(e: ast.Node) -> bool:
    match e:
        case ast.BoolExpr() | ast.NullTest() | ast.BooleanTest():
            return True
        case ast.A_Const(val=ast.Boolean()):
            return True
        case ast.SubLink(
            subLinkType=SubLinkType.EXISTS_SUBLINK
            | SubLinkType.ANY_SUBLINK
            | SubLinkType.ALL_SUBLINK
        ):
            return True
        case ast.A_Expr(kind=kind) if kind in _PREDICATE_KINDS:
            return True
        case _:
            return operator(e) in COMPARISONS or is_strict_binary_predicate(e)


def is_strict_binary_predicate(e: ast.Node) -> bool:
    if isinstance(e, ast.A_Expr) and e.kind in _LIKE_KINDS:
        return True
    return operator(e) in STRICT_PREDICATES


# ╔══════════════════════════════════════╗
# ║          CAST                        ║
# ╚══════════════════════════════════════╝


def is_cast_row(e: ast.Node) -> bool:
    """ROW(...)::t, through any number of casts"""
    match e:
        case ast.TypeCast(arg=ast.RowExpr()):
            return True
        case ast.TypeCast(arg=ast.TypeCast() as inner):
            return is_cast_row(inner)
    return False


# ╔══════════════════════════════════════╗
# ║          FUNCTION                    ║
# ╚══════════════════════════════════════╝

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
NULL_FROM_INFINITY = frozenset(("time", "timetz"))


def _builtin_call(f: ast.FuncCall) -> str | None:
    """the name f calls, when written f(...) or pg_catalog.f(...): the built-in function of
    that name (a user's ext.count is another function)"""
    match f.funcname:
        case (ast.String(sval=name),) | (
            ast.String(sval="pg_catalog"),
            ast.String(sval=name),
        ):
            return name
    return None


def never_null_call(e: ast.Node) -> bool:
    """count(...), now(): the calls infer knows never NULL"""
    return isinstance(e, ast.FuncCall) and _builtin_call(e) in NEVER_NULL_CALLS


# NOTE: CLAUDE: used only under is_strict_binary_predicate..
def operands(e: ast.Node) -> tuple[ast.Node, ast.Node]:
    """the two operands of a binary operation, an operator or a call"""
    match e:
        case ast.A_Expr(
            kind=A_Expr_Kind.AEXPR_SIMILAR,
            lexpr=ast.Node() as l,
            rexpr=ast.FuncCall(args=(ast.Node() as pattern,)),
        ):  # the grammar writes SIMILAR TO's pattern similar_to_escape(pattern)
            return l, pattern
        # an operator's two operands (a prefix operator, -a, has no left one)
        case (
            ast.A_Expr(lexpr=ast.Node() as l, rexpr=ast.Node() as r)
            | ast.FuncCall(args=(ast.Node() as l, ast.Node() as r))
        ):
            return l, r
    raise AssertionError(type(e).__name__)


def is_plain_aggregate(select: ast.SelectStmt) -> bool:
    """
    one row even without input row. The tree names calls without resolving them: any call
    outside a window may be an aggregate (sound, the query may return that row)
    """
    group = select.groupClause
    if group:  # GROUP BY () is one group, any other GROUP BY one row per group
        return all(
            isinstance(g, ast.GroupingSet)
            and g.kind is GroupingSetKind.GROUPING_SET_EMPTY
            for g in group
        )
    if select.havingClause is not None:
        return True
    clauses = (
        *(t.val for t in select.targetList or ()),
        *(s.node for s in select.sortClause or ()),
        *(select.distinctClause or ()),
        *(select.windowClause or ()),
    )
    nodes = (
        f
        for clause in clauses
        if clause is not None
        for f in walk(clause, ast.SelectStmt)  # a subquery's calls are its own
    )
    for f in nodes:
        match f:
            # a window call keeps the rows. JSON_ARRAYAGG and JSON_OBJECTAGG are their own
            # nodes, not FuncCalls: SELECT json_arrayagg(1) WHERE false returns one row
            case (
                ast.FuncCall(over=None)
                | ast.JsonArrayAgg(constructor=ast.JsonAggConstructor(over=None))
                | ast.JsonObjectAgg(constructor=ast.JsonAggConstructor(over=None))
            ):
                return True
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
