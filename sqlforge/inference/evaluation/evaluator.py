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

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Formula, Kind
from sqlforge.inference.exception import Unsupported
from sqlforge.inference.structures.col import CCol
from sqlforge.inference.structures.eval import (
    CompositeV,
    Pred,
    Scalar,
    Tuple,
    Unknown,
    Val,
    Value,
)

from .env import Env
from .notebook import ALL_NULL, ALL_SET, DOTTED_FIELD, PRED, Notebook
from .syntax import DATETIME, Comparison, Quantifier, is_cast_row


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
                return Val.load(self.env.item(n, up), e)

            case ast.Var(
                varno=int() as n, varattno=int() as attno, varlevelsup=int() as up
            ):
                if attno < 0:  # system
                    return Scalar(Val.load(self.env.item(n, up), e).null, "scalar", e)
                return Val.load(self.env.item(n, up), e).field(attno - 1, e)

            # rewritten tree: a * comes expanded, one column per field

            case ast.A_Indirection(
                arg=ast.Node() as arg,
                indirection=(*steps, ast.String()),
            ):
                # (base).f, one step at a time: (base).a.b is ((base).a).b
                base = (
                    ast.A_Indirection(arg=arg, indirection=tuple(steps))
                    if steps
                    else arg
                )
                match self.eval(base):
                    case CompositeV():
                        # rewritten tree: a FieldSelect, its field's number (fieldnum):
                        # v.field(fieldnum - 1, e)
                        return Unknown(ctx.fresh(Kind.MAYBE), e)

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

            # rewritten tree: a Const, its type (consttype): unknown when PostgreSQL left a
            # string literal untyped, its type decided by its use
            case ast.A_Const(val=val):  # a string constant's type is decided by its use
                untyped = isinstance(val, ast.String)
                return Scalar(ctx.false, "untyped" if untyped else "scalar", e)

            case ast.SubLink(
                subLinkType=SubLinkType.EXPR_SUBLINK,
                subselect=ast.SelectStmt() as query,
            ):
                sub = self._subquery(query)  # scalar subquery
                cols = sub.relation.columns
                if len(cols) == 1 and isinstance(c := cols[0], CCol):
                    return CompositeV(sub.scalar_null, c.type, e, c.stored, c.fields)
                return Val.fresh(
                    cols[0].type if len(cols) == 1 else "unknown",
                    sub.scalar_null,
                    e,
                    ctx,
                )

            case ast.CoalesceExpr(args=args) | ast.MinMaxExpr(args=args):
                options = [self.eval(x) for x in args or ()]
                null = ctx.all(v.null for v in options)
                # rewritten tree: the type is the node's (coalescetype, minmaxtype)
                # COALESCE: the first argument that isn't NULL
                # if isinstance(e, ast.CoalesceExpr):
                #     return pick(
                #         "unknown", null, [(~v.null, v) for v in options], e, ctx
                #     )
                # GREATEST, LEAST: which argument wins depends on the values
                return Unknown(null, e)

            case ast.A_Expr(
                kind=A_Expr_Kind.AEXPR_NULLIF,
                lexpr=ast.Node() as left,
                rexpr=ast.Node() as right,
            ):
                l, r = self.eval(left), self.eval(right)
                null = l.null | self._compare_values("=", l, r).t
                if isinstance(l, CompositeV):  # l itself, or NULL
                    return CompositeV(null, l.type, e, l.stored, l.fields)
                # rewritten tree: a NullIfExpr, its type (opresulttype)
                return Unknown(null, e)
            case ast.CaseExpr():
                arms = [(taken, self.eval(x)) for taken, x in self._case(e)]
                null = ctx.any(taken & v.null for taken, v in arms)
                # rewritten tree: the type is the node's (casetype)
                # return pick("unknown", null, arms, e, ctx)
                return Unknown(null, e)
            # rewritten tree: an expression whose type is boolean (its node's result type)
            # is a predicate: Scalar(self.pred(e).as_null, "scalar", e)

            # rewritten tree: an operator is an OpExpr, a call a FuncExpr, its routine by OID
            # (opno, funcid). NULL when an operand is, for the strict ones: -x, ~x, +x,
            # a + b (STRICT_OPERATORS), power(a, b) (OPERATOR_CALLS); a || b only when a
            # side is NULL, an array or jsonb side aside (the notebook's CONCAT fact)

            case ast.TypeCast(arg=ast.Node() as this):
                # rewritten tree: the cast's node gives its type (FuncExpr.funcresulttype,
                # RelabelType, CoerceViaIO, ArrayCoerceExpr: resulttype) and its function
                # (funcid): only a cast to time or timetz gives NULL from a value, an
                # infinite timestamp (NULL_FROM_INFINITY). Until then, any cast may
                cast = self.eval(this).cast("unknown", e, ctx)
                return replace(cast, null=cast.null | ctx.fresh(Kind.MAYBE))

            case ast.CollateClause(arg=ast.Node() as this):
                return self.eval(this)

            case ast.A_ArrayExpr() | ast.SubLink(subLinkType=SubLinkType.ARRAY_SUBLINK):
                return Scalar(ctx.false, "scalar", e)

            case ast.SQLValueFunction(op=op) if op in DATETIME:
                return Scalar(ctx.false, "scalar", e)

            # this block should stay here
            # rewritten tree: the call's routine (FuncExpr.funcid, Aggref.aggfnoid):
            # count(...) and now() are never NULL (NEVER_NULL_CALLS)
            case ast.FuncCall():
                return Unknown(self._func(e), e)

            case _:
                return Unknown(ctx.fresh(Kind.MAYBE), e)

    def pred(self, e: ast.Node) -> Pred:
        # rewritten tree: a predicate's three-valued truth (WHERE, ON,
        # CASE WHEN). Its cases change to the tree's nodes (OpExpr, ScalarArrayOpExpr,
        # BoolExpr...)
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

            # rewritten tree: a comparison is an OpExpr, its operator (opno) one of =, <>,
            # <, >, <=, >= (COMPARISONS): self._compare_values; two rows compared are a
            # RowCompareExpr: self._compare_rows. x op ANY|ALL (array) is a
            # ScalarArrayOpExpr (opno, useOr), x op ANY|ALL (SELECT ...) and x IN (SELECT
            # ...) a SubLink whose testexpr holds the operator: self._quantified. x LIKE
            # ANY (array): NULL when x is, an element may be NULL too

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

            # rewritten tree: x [NOT] IN (a, b) is a ScalarArrayOpExpr, = ANY or <> ALL:
            # self._quantified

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

            # rewritten tree: [NOT] BETWEEN [SYMMETRIC] comes as a BoolExpr of OpExprs

            # rewritten tree: a LIKE b, a ~ b, regexp_like(a, b)... is an OpExpr or a
            # FuncExpr whose routine (opno, funcid) is a strict predicate (STRICT_PREDICATES,
            # OPERATOR_CALLS): known when no operand is NULL

            # rewritten tree: a boolean expression (its type) unknown here is NULL by a
            # reusable fact (the notebook's UNKNOWN), the same at each use
            case _:
                return Pred.known(
                    holds=self.notebook.holds(PRED, e),
                    known=~self.eval(e).null,
                )

    def _all(self, ps: Sequence[Pred]):
        return Pred(self.ctx.all(p.t for p in ps), self.ctx.any(p.f for p in ps))

    def _any(self, ps: Sequence[Pred]):
        return Pred(self.ctx.any(p.t for p in ps), self.ctx.all(p.f for p in ps))

    def _compare_values(self, op: Comparison, l: Value, r: Value) -> Pred:
        """
        record operator record (9.25.6)
        """
        # rewritten tree: a comparison's truth, NULL when an operand is;
        # the tree gives the operator (opno), not its truth
        if op in ("=", "<>"):
            eq = self._are_values_equal(l, r)
            holds = eq if op == "=" else ~eq
        else:
            holds = self.notebook.compare(op, l.key, r.key)

        return Pred.known(holds, ~l.null & ~r.null)

    def _are_values_equal(self, l: Value, r: Value) -> Formula:
        """equality of two non-NULL values; NULL fields compare equal"""
        # rewritten tree: two values equal, rows field by field (IS NOT
        # DISTINCT FROM, NULLIF, CASE x WHEN v)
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
        # rewritten tree: IS [NOT] DISTINCT FROM, the tree's DistinctExpr
        # (under a NOT)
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
        # rewritten tree: ROW(a, b) < ROW(c, d), the tree's
        # RowCompareExpr: the first unequal pair decides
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
        # rewritten tree: x op ANY|ALL, the tree's ScalarArrayOpExpr
        # (useOr) and SubLink (testexpr): an ARRAY[...] expanded, anything else
        # summarized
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

        # rewritten tree: ANY|ALL over elements not seen (a subquery's
        # rows, an array value): logic only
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

    def _is(self, e: ast.NullTest | ast.BooleanTest) -> Pred:
        #   rewritten tree: IS [NOT] NULL, TRUE, FALSE, UNKNOWN: the tree's
        # NullTest and BooleanTest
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
        # rewritten tree: a row IS NULL when all its fields are, IS NOT
        # NULL when none is (the tree's NullTest.argisrow says when)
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

    def _branches(self, paths: Sequence[tuple[Formula, Pred]]) -> Pred:
        """the Pred of the branch that is taken; no branch taken is NULL"""
        # rewritten tree: the truth of the branch taken (CASE, COALESCE
        # in a predicate)
        return Pred(
            self.ctx.any(taken & p.t for taken, p in paths),
            self.ctx.any(taken & p.f for taken, p in paths),
        )

    def _case(self, expr: ast.CaseExpr) -> Sequence[tuple[Formula, ast.Node]]:
        """
        each arm with the condition to take it. In CASE x WHEN v, x is evaluated once and
        compared to each v with = (Postgres compares rows there as composite values).
        """
        # rewritten tree: each CASE arm with the condition to take it
        # (CASE x WHEN v compares x = v); the tree's CaseExpr has this shape, its
        # defresult always set
        xv = None if expr.arg is None else self.eval(expr.arg)
        paths, none_taken = [], self.ctx.true
        for i in expr.args or ():  # CaseWhen
            if xv is None:
                t, _ = self.pred(i.expr)
            else:
                t, _ = self._compare_values("=", xv, self.eval(i.expr))
            paths.append((none_taken & t, i.result))
            none_taken &= ~t
        # rewritten tree: defresult is always there, a NULL Const when ELSE is missing
        if expr.defresult is None:
            raise Unsupported("CASE without ELSE: no rewritten tree yet")
        paths.append((none_taken, expr.defresult))
        return paths

    def _coalesce(self, items: Sequence[ast.Node]) -> Pred:
        """the first argument that isn't NULL decides"""
        # rewritten tree: COALESCE in a predicate: the first argument
        # that isn't NULL decides
        paths, null_so_far = [], self.ctx.true
        for item in items:
            p = self.pred(item)
            paths.append((null_so_far & ~p.as_null, p))
            null_so_far &= p.as_null
        return self._branches(paths)

    def _func(self, e: ast.FuncCall):
        # rewritten tree: a call is maybe NULL until the function work
        # (the tree names its routine: funcid)
        return self.ctx.fresh(Kind.MAYBE)

    def _subquery(self, expr: ast.SelectStmt):
        # rewritten tree: a SubLink's query (a Query in the tree)
        # analysed one level down; it may be empty, its invariant added for when it
        # isn't
        sub = self.env.analyzer.subquery(expr, self.env)
        self.env.analyzer.side.append((~sub.empty).implies(sub.relation.invariant))
        return sub
