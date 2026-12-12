from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass, replace
from functools import reduce

from pglast import ast
from pglast.enums import (
    A_Expr_Kind,
    BoolExprType,
    BoolTestType,
    NullTestType,
    SubLinkType,
)

from sqlforge.inference.catalog import Catalog, PGKey
from sqlforge.inference.context import Formula, Kind
from sqlforge.inference.exception import StarNotExpanded
from sqlforge.inference.structures.col import CCol
from sqlforge.inference.structures.eval import (
    AbstractType,
    CompositeV,
    Pred,
    Scalar,
    Tuple,
    Unknown,
    Value,
    load,
    pick,
    to_value,
)
from sqlforge.inference.structures.types import common_type

from .env import Env
from .notebook import ALL_NULL, ALL_SET, CONCAT, DOTTED_FIELD, PRED, UNKNOWN, Notebook
from .syntax import (
    ARRAY_QUANTIFIERS,
    BETWEEN_KINDS,
    COMPARISONS,
    DATETIME,
    NULL,
    NULL_FROM_INFINITY,
    STRICT_PREDICATES,
    SUBQUERY_QUANTIFIERS,
    Comparison,
    Quantifier,
    is_boolean_expr,
    is_cast_row,
    is_empty_value,
    is_strict_binary_operator,
    is_strict_binary_predicate,
    never_null_call,
    operands,
    operator,
)


@dataclass(frozen=True, slots=True)
class Evaluator:
    env: Env

    @property
    def ctx(self):
        return self.env.analyzer.ctx

    @property
    def notebook(self) -> Notebook:
        return self.env.analyzer.notebook

    @property
    def catalog(self) -> Catalog:
        return self.env.analyzer.catalog

    def eval(self, e: ast.Node) -> Value:
        ctx = self.ctx

        match e:
            case ast.Var(varno=int() as n, varattno=0, varlevelsup=int() as up):
                return load(self.env.item(n, up), e)

            case ast.Var(
                varno=int() as n, varattno=int() as attno, varlevelsup=int() as up
            ):
                if attno < 0:  # system
                    return Scalar(load(self.env.item(n, up), e).null, "scalar", e)
                return load(self.env.item(n, up), e).field(attno - 1, e)

            case ast.A_Indirection(arg=ast.Var(), indirection=(ast.A_Star(),)):
                raise StarNotExpanded("c.* must be expanded")

            case ast.A_Indirection(
                arg=ast.Node() as arg,
                indirection=(*steps, ast.String(sval=str() as field)),
            ):
                # (base).f, one step at a time: (base).a.b is ((base).a).b
                base = (
                    ast.A_Indirection(arg=arg, indirection=tuple(steps))
                    if steps
                    else arg
                )
                match self.eval(base):
                    case CompositeV() as v:
                        return v.field(v.type.index(field), e)

                    case Unknown(null=null, key=key):
                        null = null | (
                            ~self.notebook.holds(ALL_SET, key)
                            & (
                                self.notebook.holds(ALL_NULL, key)
                                | (self.notebook.null(DOTTED_FIELD, e))
                            )
                        )
                        return Unknown(null, e)

                    case _:  # (ROW(a, b)).f1: rare, stay unknown
                        return Unknown(ctx.fresh(Kind.MAYBE), e)

            case ast.RowExpr(args=args):
                return Tuple(ctx.false, e, args or (), self.eval)

            case ast.ParamRef(number=int() as n):
                return Unknown(ctx.param(n), e)

            case ast.A_Const(isnull=True):
                return Scalar(ctx.true, "untyped", e)

            case ast.A_Const(val=val):  # a string constant's type is decided by its use
                untyped = isinstance(val, ast.String)
                return Scalar(ctx.false, "untyped" if untyped else "scalar", e)

            case _ if never_null_call(e):  # count(...), now()
                return Scalar(ctx.false, "scalar", e)

            case ast.SubLink(
                subLinkType=SubLinkType.EXPR_SUBLINK,
                subselect=ast.SelectStmt() as query,
            ):
                sub = self._subquery(query)  # scalar subquery
                cols = sub.relation.columns
                if len(cols) == 1 and isinstance(c := cols[0], CCol):
                    return CompositeV(sub.scalar_null, c.type, e, c.stored, c.fields)
                return to_value(
                    cols[0].type if len(cols) == 1 else "unknown",
                    sub.scalar_null,
                    e,
                    ctx,
                )

            case ast.CoalesceExpr(args=args) | ast.MinMaxExpr(args=args):
                options = [(x, self.eval(x)) for x in args or ()]
                type = same_type([(x, v.type) for x, v in options])
                null = ctx.all(v.null for _, v in options)
                # COALESCE: the first argument that isn't NULL
                if isinstance(e, ast.CoalesceExpr):
                    return pick(type, null, [(~v.null, v) for _, v in options], e, ctx)
                # GREATEST, LEAST: which argument wins depends on the values
                return to_value(type, null, e, ctx)

            case ast.A_Expr(
                kind=A_Expr_Kind.AEXPR_NULLIF,
                lexpr=ast.Node() as left,
                rexpr=ast.Node() as right,
            ):
                l, r = self.eval(left), self.eval(right)
                null = l.null | self._compare_values("=", l, r).t
                if isinstance(l, CompositeV):  # l itself, or NULL
                    return CompositeV(null, l.type, e, l.stored, l.fields)
                return to_value(r.type if l.type == "untyped" else l.type, null, e, ctx)

            case ast.CaseExpr():
                arms = [(taken, x, self.eval(x)) for taken, x in self._case(e)]
                null = ctx.any(taken & v.null for taken, _, v in arms)
                type = same_type([(x, v.type) for _, x, v in arms])
                return pick(type, null, [(taken, v) for taken, _, v in arms], e, ctx)

            case _ if is_boolean_expr(e):
                return Scalar(self.pred(e).as_null, "scalar", e)

            case ast.A_Expr(
                kind=A_Expr_Kind.AEXPR_OP,
                name=(ast.String(sval="-" | "~" | "+"),),
                lexpr=None,
                rexpr=ast.Node() as this,
            ):  # -x, ~x, +x
                return Scalar(self.eval(this).null, "scalar", e)

            case ast.TypeCast(arg=ast.Node() as this, typeName=ast.TypeName() as to):
                try:
                    value = self.eval(this)
                except StarNotExpanded:  # CAST(t.* AS type): the row of t
                    match this:
                        case ast.A_Indirection(
                            arg=ast.Var(varno=int() as n, varlevelsup=int() as up)
                        ):
                            value = load(self.env.item(n, up), this)
                        case _:
                            raise
                cast = value.cast(self._cast_type(to), e, ctx)
                if self._cast_gives_null(value, to):  # an infinite timestamp to time
                    return replace(cast, null=cast.null | ctx.fresh(Kind.MAYBE))
                return cast

            case ast.CollateClause(arg=ast.Node() as this):
                return self.eval(this)

            case ast.A_Expr(lexpr=ast.Node() as l, rexpr=ast.Node() as r) if (
                operator(e) == "||"
            ):
                null = self.notebook.null(CONCAT, e) & (
                    self.eval(l).null | self.eval(r).null
                )
                return Unknown(null, e)

            case _ if is_strict_binary_operator(e):  # a + b, power(a, b)
                l, r = operands(e)
                return Scalar(self.eval(l).null | self.eval(r).null, "scalar", e)

            case ast.A_ArrayExpr() | ast.SubLink(subLinkType=SubLinkType.ARRAY_SUBLINK):
                return Scalar(ctx.false, "scalar", e)

            case ast.SQLValueFunction(op=op) if op in DATETIME:
                return Scalar(ctx.false, "scalar", e)

            # this block should stay here
            case ast.FuncCall():
                return Unknown(self._func(e), e)

            case _:
                return Unknown(ctx.fresh(Kind.MAYBE), e)

    def _cast_type(self, to: ast.TypeName) -> AbstractType:
        """
        the type a cast gives, the catalog's by its name. An array is a scalar here (arrays
        aren't followed through casts)
        """
        if to.arrayBounds:
            return "scalar"
        key = _type_key(to)
        if key is None:
            return "unknown"
        if (found := self.catalog.pg_type(key)) is not None:
            return self.catalog.abstract_type(found.oid)
        # not among the types the statements use, so not a user's (they all are): a
        # built-in type, a scalar unless it may be a composite. pg_catalog's composites are
        # its catalogs' rows, all named pg_*, information_schema's are its views; record's
        # fields are unknown
        ns, name = key
        path = self.catalog.search_path
        builtin = ns == "pg_catalog" or (
            ns is None and "information_schema" not in path
        )
        if builtin and not name.startswith("pg_") and name != "record":
            return "scalar"
        return "unknown"

    def _cast_gives_null(self, value: Value, to: ast.TypeName) -> bool:
        """
        PostgreSQL casts an infinite timestamp to time or timetz (or a domain over them) as
        NULL, and the engine doesn't know the value's type: a typed value may give NULL. A
        string constant is read by the type's input function instead, and an array's
        elements are cast inside it. A known gap: jsonb's null cast to int, numeric, bool
        or float is NULL on PostgreSQL 18 (an error on 16), which the target type can't tell
        """
        key = _type_key(to)
        if value.type == "untyped" or to.arrayBounds or key is None:
            return False
        match self.catalog.base_type(key):
            case None:  # not among the types the statements use: a built-in one
                return key[0] in (None, "pg_catalog") and key[1] in NULL_FROM_INFINITY
            case base:
                return base.ns == "pg_catalog" and base.name in NULL_FROM_INFINITY

    def pred(self, e: ast.Node) -> Pred:
        ctx = self.ctx
        match e:
            case ast.BoolExpr(boolop=BoolExprType.AND_EXPR, args=args):
                return reduce(Pred.__and__, map(self.pred, args or ()))

            case ast.BoolExpr(boolop=BoolExprType.OR_EXPR, args=args):
                return reduce(Pred.__or__, map(self.pred, args or ()))

            case ast.BoolExpr(boolop=BoolExprType.NOT_EXPR, args=(this,)):
                return ~self.pred(this)

            case ast.A_Const(isnull=True):
                return Pred(ctx.false, ctx.false)

            case ast.A_Const(val=ast.Boolean(boolval=truth)):
                p = Pred.binary(ctx.true)
                return p if truth else ~p

            case ast.NullTest() | ast.BooleanTest():
                return self._is(e)

            case ast.A_Expr(lexpr=ast.Node() as l, rexpr=ast.Node() as r) if (
                op := operator(e)
            ) in COMPARISONS:
                return self._compare(op, self.eval(l), self.eval(r))

            case ast.A_Expr(
                kind=A_Expr_Kind.AEXPR_OP_ANY | A_Expr_Kind.AEXPR_OP_ALL as kind,
                name=(ast.String(sval=op),),
                lexpr=ast.Node() as l,
                rexpr=ast.Node() as r,
            ) if op in COMPARISONS:  # x = ANY(array), SOME is ANY
                return self._quantified(op, l, ARRAY_QUANTIFIERS[kind], r)

            case ast.A_Expr(
                kind=A_Expr_Kind.AEXPR_OP_ANY | A_Expr_Kind.AEXPR_OP_ALL,
                name=(ast.String(sval=op),),
                lexpr=ast.Node() as l,
                rexpr=ast.A_ArrayExpr(elements=(_, *_)),
            ) if op in STRICT_PREDICATES:
                # x LIKE ANY (ARRAY['a%', ...]): a NULL x gives NULL, as each element would;
                # an element may be NULL too. (An empty array would decide without x.)
                return Pred.known(
                    holds=self.notebook.holds(PRED, e),
                    known=~self.eval(l).null & ~ctx.fresh(Kind.MAYBE),
                )

            case ast.SubLink(
                subLinkType=SubLinkType.ANY_SUBLINK | SubLinkType.ALL_SUBLINK as kind,
                testexpr=ast.Node() as l,
                subselect=ast.SelectStmt() as query,
            ) if (op := _sublink_operator(e)) in COMPARISONS:  # x IN (SELECT ...) too
                return self._quantified(op, l, SUBQUERY_QUANTIFIERS[kind], query)

            case ast.A_Expr(
                kind=A_Expr_Kind.AEXPR_NOT_DISTINCT,
                lexpr=ast.Node() as l,
                rexpr=ast.Node() as r,
            ):
                return Pred.binary(self._not_distinct(l, r))

            case ast.A_Expr(
                kind=A_Expr_Kind.AEXPR_DISTINCT,
                lexpr=ast.Node() as l,
                rexpr=ast.Node() as r,
            ):
                return Pred.binary(~self._not_distinct(l, r))

            case ast.A_Expr(
                kind=A_Expr_Kind.AEXPR_IN,
                name=(ast.String(sval=op),),
                lexpr=ast.Node() as l,
                rexpr=tuple() as items,
            ):
                p = self._in(l, items)
                return ~p if op == "<>" else p

            case ast.SubLink(
                subLinkType=SubLinkType.EXISTS_SUBLINK,
                subselect=ast.SelectStmt() as query,
            ):
                sub = self._subquery(query)
                return Pred.binary(~sub.empty)

            case ast.CaseExpr():
                return self._branches(
                    [(taken, self.pred(then)) for taken, then in self._case(e)]
                )

            case ast.CoalesceExpr(args=args):
                return self._coalesce(args or ())

            case ast.A_Expr(
                kind=A_Expr_Kind() as kind,
                lexpr=ast.Node() as x,
                rexpr=(ast.Node() as low, ast.Node() as high),
            ) if kind in BETWEEN_KINDS:
                return self._between(kind, x, low, high)

            case _ if is_strict_binary_predicate(e):  # a LIKE b, regexp_like(a, b)
                l, r = operands(e)
                return Pred.known(
                    holds=self.notebook.holds(PRED, e),
                    known=~self.eval(l).null & ~self.eval(r).null,
                )

            case _:
                return Pred.known(
                    holds=self.notebook.holds(PRED, e),
                    known=(
                        ~self.notebook.null(UNKNOWN, e)
                        if is_boolean_expr(e)
                        else ~self.eval(e).null
                    ),
                )

    def _all(self, ps: Sequence[Pred]):
        return Pred(self.ctx.all(p.t for p in ps), self.ctx.any(p.f for p in ps))

    def _any(self, ps: Sequence[Pred]):
        return Pred(self.ctx.any(p.t for p in ps), self.ctx.all(p.f for p in ps))

    def _compare(self, op: Comparison, l: Value, r: Value) -> Pred:
        match l, r:
            case (Tuple(), Tuple()):
                return self._compare_rows(op, l, r)

            # ROW(...) = (SELECT ...)
            case (Tuple(), _) if isinstance(r.key, ast.SubLink):
                return Pred.fresh(self.ctx)

            case _:
                return self._compare_values(op, l, r)

    def _compare_values(self, op: Comparison, l: Value, r: Value) -> Pred:
        """
        record operator record (9.25.6)
        """
        if op in ("=", "<>"):
            eq = self._are_values_equal(l, r)
            holds = eq if op == "=" else ~eq
        else:
            holds = self.notebook.compare(op, l.key, r.key)

        return Pred.known(holds, ~l.null & ~r.null)

    def _are_values_equal(self, l: Value, r: Value) -> Formula:
        """equality of two non-NULL values; NULL fields compare equal"""
        match l, r:
            case Tuple(args=lk), Tuple(args=rk):
                return self.ctx.all(
                    self._not_distinct(x, y) for x, y in zip(lk, rk, strict=True)
                )

            case Tuple() | CompositeV(), Tuple() | CompositeV():
                ln, rn = l.nulls, r.nulls
                same_nulls = self.ctx.all(
                    (nl & nr) | (~nl & ~nr) for nl, nr in zip(ln, rn)
                )
                return same_nulls & self.notebook.compare("=", l.key, r.key)

            case _:
                return self.notebook.compare("=", l.key, r.key)

    def _not_distinct(self, left: ast.Node, right: ast.Node) -> Formula:
        l, r = self.eval(left), self.eval(right)
        return (l.null & r.null) | (~l.null & ~r.null & self._are_values_equal(l, r))

    def _compare_rows(
        self,
        op: Comparison,
        l: Tuple,
        r: Tuple,
        lv: Sequence[Value] | None = None,
    ) -> Pred:
        """
        row_constructor operator row_constructor (9.25.5)
        """
        ctx = self.ctx
        pairs = list(
            zip(
                [self.eval(k) for k in l.args] if lv is None else lv,
                [self.eval(k) for k in r.args],
                strict=True,
            )
        )
        eq = [self._compare_values("=", a, b) for a, b in pairs]

        match op:
            case "=":
                return self._all(eq)
            case "<>":
                return ~self._all(eq)

        strict = "<" if op in ("<", "<=") else ">"
        paths: Sequence[tuple[Formula, Pred]] = []
        equal_so_far = ctx.true

        for (a, b), (eq_t, eq_f) in zip(pairs, eq):
            paths.append(
                (equal_so_far & eq_f, self._compare_values(strict, a, b))
            )  # first unequal pair decides
            equal_so_far &= eq_t
        paths.append(
            (
                equal_so_far,
                Pred.binary(ctx.true if op in ("<=", ">=") else ctx.false),
            )
        )
        return self._branches(paths)

    def _quantified(
        self,
        op: Comparison,
        left: ast.Node,
        quantifier: Quantifier,
        inner: ast.Node,
    ) -> Pred:
        """
        left op ANY | ALL (array | subquery), SOME is ANY (9.24.3-4, 9.25.3-4).
        - ARRAY[...] is expanded, one comparison per element; rows compare as composite values.
        - a subquery is summarized (_quantify_unseen); a ROW(...) on the left compares field by field.
        - any other array (column, parameter, function, ARRAY(SELECT ...)) is summarized too,
          and a NULL array gives NULL.
        """
        ctx = self.ctx
        match inner:
            case ast.A_ArrayExpr(elements=items) if not any(
                isinstance(i, (ast.SubLink, ast.A_ArrayExpr)) for i in items or ()
            ):
                l = self.eval(left)
                preds = [self._compare_values(op, l, self.eval(i)) for i in items or ()]
                return self._any(preds) if quantifier == "any" else self._all(preds)

            case ast.SelectStmt():  # the subquery of x op ANY (SELECT ...)
                sub = self._subquery(inner)
                if is_cast_row(left):
                    return Pred.fresh(ctx)
                can_null = any(ctx.sat(sub.relation.invariant & n) for n in sub.nulls)
                match self.eval(left):
                    case Tuple(
                        nulls=nulls
                    ):  # written ROW(...): one NULL-ness per field
                        lnulls = nulls
                    case l:
                        lnulls = [l.null]
                return self._quantify_unseen(
                    op, quantifier, lnulls, sub.empty, can_null
                )

            case (
                _
            ):  # an array value: its elements may be NULL, so the result may be NULL
                p = self._quantify_unseen(
                    op,
                    quantifier,
                    [self.eval(left).null],
                    ctx.fresh(Kind.EMPTY),
                    True,
                )
                return p.when(~self.eval(inner).null)

    def _quantify_unseen(
        self,
        op: Comparison,
        quantifier: Quantifier,
        lnulls: Sequence[Formula],
        empty: Formula,
        can_null: bool,
    ) -> Pred:

        ctx = self.ctx
        all_set = ctx.all(~n for n in lnulls)
        any_set = ctx.any(~n for n in lnulls)
        match op:
            case "=":
                can_true, can_false = all_set, any_set
            case "<>":
                can_true, can_false = any_set, all_set
            case _:
                can_true = can_false = ~lnulls[0] if lnulls else ctx.true
        never_null = all_set & (ctx.false if can_null else ctx.true)
        some_true, some_false = ctx.fresh(Kind.TRUTH), ctx.fresh(Kind.TRUTH)

        if quantifier == "any":
            true = ~empty & can_true & some_true
            false = empty | (~some_true & can_false & (never_null | some_false))
        else:
            false = ~empty & can_false & some_false
            true = empty | (~some_false & can_true & (never_null | some_true))
        return Pred(true, false)

    def _in(self, left: ast.Node, items: tuple[ast.Node, ...]) -> Pred:
        """x IN (a, b) (x IN (SELECT ...) is a SubLink)"""
        if any(is_cast_row(x) for x in (left, *items)):
            return Pred.fresh(self.ctx)

        l = self.eval(left)
        return self._any([self._compare("=", l, self.eval(i)) for i in items])

    def _is(self, e: ast.NullTest | ast.BooleanTest) -> Pred:
        match e:
            case ast.BooleanTest(
                arg=ast.Node() as left, booltesttype=BoolTestType() as test
            ):  # IS [NOT] TRUE...
                p = self.pred(left)
                holds = {
                    BoolTestType.IS_TRUE: p.t,
                    BoolTestType.IS_NOT_TRUE: ~p.t,
                    BoolTestType.IS_FALSE: p.f,
                    BoolTestType.IS_NOT_FALSE: ~p.f,
                    BoolTestType.IS_UNKNOWN: p.as_null,
                    BoolTestType.IS_NOT_UNKNOWN: ~p.as_null,
                }[test]
                return Pred.binary(holds)

            case ast.NullTest(arg=ast.Node() as left, nulltesttype=test):
                negate = test is NullTestType.IS_NOT_NULL
                return Pred.binary(self._null_test(self.eval(left), negate))

            case _:
                return Pred.fresh(self.ctx)

    def _null_test(self, value: Value, negate: bool) -> Formula:
        """
        value IS NULL, or IS NOT NULL when negate. A row IS NULL when it is NULL or all its
        fields are, IS NOT NULL when it isn't and none of its fields is: ROW(1, NULL) is
        neither
        """
        match value:
            case CompositeV(null=null, nulls=nulls) | Tuple(null=null, nulls=nulls):
                if negate:
                    return ~null & self.ctx.all(~f for f in nulls)
                return null | self.ctx.all(nulls)

            case Scalar(null=null):
                return ~null if negate else null

            # may be a row too: ALL_SET and ALL_NULL are facts on its fields
            case Unknown(null=null, key=key):
                if negate:
                    return ~null & self.notebook.holds(ALL_SET, key)
                return null | self.notebook.holds(ALL_NULL, key)

    def _between(
        self, kind: A_Expr_Kind, x: ast.Node, low: ast.Node, high: ast.Node
    ) -> Pred:
        """x [NOT] BETWEEN [SYMMETRIC] low AND high"""
        xv, lv, hv = (
            self.eval(x),
            self.eval(low),
            self.eval(high),
        )  # each evaluated once
        p = self._compare(">=", xv, lv) & self._compare("<=", xv, hv)
        if kind in (A_Expr_Kind.AEXPR_BETWEEN_SYM, A_Expr_Kind.AEXPR_NOT_BETWEEN_SYM):
            p |= self._compare(">=", xv, hv) & self._compare("<=", xv, lv)
        if kind in (A_Expr_Kind.AEXPR_NOT_BETWEEN, A_Expr_Kind.AEXPR_NOT_BETWEEN_SYM):
            return ~p
        return p

    def _branches(self, paths: Sequence[tuple[Formula, Pred]]) -> Pred:
        """the Pred of the branch that is taken; no branch taken is NULL"""
        return Pred(
            self.ctx.any(taken & p.t for taken, p in paths),
            self.ctx.any(taken & p.f for taken, p in paths),
        )

    def _case(self, expr: ast.CaseExpr) -> Sequence[tuple[Formula, ast.Node]]:
        """
        each arm with the condition to take it. In CASE x WHEN v, x is evaluated once and
        compared to each v with = (Postgres compares rows there as composite values).
        """
        xv = None if expr.arg is None else self.eval(expr.arg)
        paths, none_taken = [], self.ctx.true
        for i in expr.args or ():  # CaseWhen
            if xv is None:
                t, _ = self.pred(i.expr)
            else:
                t, _ = self._compare_values("=", xv, self.eval(i.expr))
            paths.append((none_taken & t, i.result))
            none_taken &= ~t
        paths.append((none_taken, NULL if expr.defresult is None else expr.defresult))
        return paths

    def _coalesce(self, items: Sequence[ast.Node]) -> Pred:
        """the first argument that isn't NULL decides"""
        paths, null_so_far = [], self.ctx.true
        for item in items:
            p = self.pred(item)
            paths.append((null_so_far & ~p.as_null, p))
            null_so_far &= p.as_null
        return self._branches(paths)

    def _func(self, e: ast.FuncCall):
        return self.ctx.fresh(Kind.MAYBE)

    def _subquery(self, expr: ast.SelectStmt):
        sub = self.env.analyzer.subquery(expr, self.env)
        self.env.analyzer.side.append((~sub.empty).implies(sub.relation.invariant))
        return sub


def _type_key(to: ast.TypeName) -> PGKey | None:
    """how the catalog names a cast's type (catalog.schema.type is never a fetched one)"""
    match [n.sval for n in to.names or ()]:
        case [name]:
            return PGKey((None, name))
        case [ns, name]:
            return PGKey((ns, name))
    return None


def _sublink_operator(e: ast.SubLink) -> str | None:
    """the comparison of x op ANY (SELECT ...): IN (SELECT ...) is written without one"""
    match e.operName:
        case None:
            return "="
        case (ast.String(sval=op),):
            return op
    return None


def same_type(options: Sequence[tuple[ast.Node, AbstractType]]) -> AbstractType:
    """CASE, COALESCE, ARRAY[...]: the type of every option that may give a value, else the type"""
    types: set[AbstractType] = {s for x, s in options if not is_empty_value(x)}
    if len(types) == 1 and "untyped" not in types:
        return types.pop()
    return common_type(s for _, s in options)
