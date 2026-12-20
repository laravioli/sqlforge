from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass
from functools import reduce
from typing import cast

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Formula, Kind
from sqlforge.inference.structures.datum import Datum
from sqlforge.inference.structures.eval import Pred, Value
from sqlforge.inference.structures.types import Composite
from sqlforge.tree.enums import BoolTestType, NullTestType, ParamKind, SubLinkType
from sqlforge.tree.nodefuncs import BOOL_OID
from sqlforge.tree.nodes import *

from .env import Env
from .notebook import PRED, Notebook
from .syntax import (
    DATETIME,
    Comparison,
    Quantifier,
    is_cast_row,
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

    def opaque(self, null: Formula, e: Expr) -> Value:
        """e's value, known only by its NULL: a composite's fields each maybe NULL"""
        return Value.opaque(null, self.catalog.type_of(e), self.ctx, e)

    def eval(self, e: Expr) -> Value:
        ctx = self.ctx

        match e:
            case Var(varno=n, varattno=0, varlevelsup=up):
                return Value(self.env.item(n, up), e)

            case Var(varno=n, varattno=attno, varlevelsup=up) if attno < 0:
                return Value(Datum(self.env.item(n, up).null, "scalar"), e)

            case Var(varno=n, varattno=attno, varlevelsup=up):
                return Value(self.env.item(n, up).field(attno, ctx), e)
            case FieldSelect(arg=arg, fieldnum=attnum):
                return Value(self.eval(arg).datum.field(attnum, ctx), e)

            case RowExpr(args=args):
                return Value(self._row(e, args or ()), e)

            # the statement's own parameter, $n: NULL by the same variable at each use
            case Param(paramkind=ParamKind.PARAM_EXTERN, paramid=n):
                return self.opaque(ctx.param(n), e)

            # a constant of its type (consttype), NULL too: a row's fields are its
            # type's, each maybe NULL ('(,)'::pair IS NULL is true), a NULL's too:
            # PostgreSQL types a set operation's NULL side with the other side's row
            # type, and in SELECT NULL UNION ALL SELECT ROW(NULL, NULL)::pair the row
            # side IS NULL as well
            case Const(constisnull=isnull):
                return self.opaque(ctx.true if isnull else ctx.false, e)

            # a scalar subquery: its one column, NULL when it has no row too
            case SubLink(subLinkType=SubLinkType.EXPR_SUBLINK, subselect=query):
                sub = self._subquery(query)
                c = sub.relation.columns[0]
                return Value(Datum(sub.scalar_null, c.type, c.fields, c.stored), e)

            # COALESCE: the first argument that isn't NULL, a row field by field; each
            # argument is of coalescetype already, PostgreSQL's cast written on it
            # (transformCoalesceExpr)
            case CoalesceExpr(args=args):
                options = [self.eval(x).datum for x in args or ()]
                col = options[-1]
                for option in reversed(options[:-1]):
                    col = option.ite(~option.null, col)
                return Value(col, e)

            # GREATEST, LEAST: NULL when all are; which argument wins depends on the values
            case MinMaxExpr(args=args):
                return self.opaque(ctx.all(self.eval(x).null for x in args or ()), e)

            # NULLIF(l, r): l itself, or NULL when l = r
            case NullIfExpr(args=(left, right)):
                l, r = self.eval(left), self.eval(right)
                null = l.null | self._compare_values("=", l, r).t
                d = l.datum
                return Value(Datum(null, d.type, d.fields, d.stored), e)

            # CASE: the arm taken, a row field by field; each arm is of casetype already,
            # PostgreSQL's cast written on it (transformCaseExpr)
            case CaseExpr():
                arms = [(taken, self.eval(x).datum) for taken, x in self._case(e)]
                col = arms[-1][1]
                for taken, arm in reversed(arms[:-1]):
                    col = arm.ite(taken, col)
                return Value(col, e)

            # a test, true or false whatever it reads: never NULL
            case (
                NullTest()
                | BooleanTest()
                | SubLink(subLinkType=SubLinkType.EXISTS_SUBLINK)
            ):
                return Value(Datum(ctx.false, "scalar"), e)

            # AND, OR, NOT and IS DISTINCT FROM: NULL when their truth is unknown.
            # pred() has a case for each, and its last case evaluates the expression:
            # a boolean operator or call (a = b), read by pred() through its strictness,
            # waits for the function work, or the two would call each other
            case BoolExpr() | DistinctExpr():
                return Value(Datum(self.pred(e).as_null, "scalar"), e)

            # rewritten tree: an operator is an OpExpr, a call a FuncExpr, its routine by OID
            # (opno, funcid). NULL when an operand is, for the strict ones: -x, ~x, +x,
            # a + b (STRICT_OPERATORS), power(a, b) (OPERATOR_CALLS); a || b only when a
            # side is NULL, an array or jsonb side aside

            # a cast that runs no function keeps the value: to a binary compatible type
            # (varchar to text), to a domain (its CHECK fails, never NULLs). Backlog 1.8:
            # a cast to a domain declared NOT NULL is never NULL (pg_type.typnotnull). A
            # domain over a row type and its base are one Composite: the value keeps
            # its fields
            case RelabelType(arg=this) | CoerceToDomain(arg=this):
                return Value(self.eval(this).datum, e)

            # a child table's row read as its parent's (inheritance, a typed table,
            # coerce_type): the same row, the parent's fields taken from it by name, as
            # an inherited column keeps its name and its type. Both are tables' row
            # types, which the catalog holds
            case ConvertRowtypeExpr(arg=this):
                row = self.eval(this).datum
                child = cast(Composite, row.type)
                parent = cast(Composite, self.catalog.type_of(e))
                by_name = dict(zip((n for n, _ in child.fields), row.fields))
                fields = tuple(by_name[n] for n, _ in parent.fields)
                return Value(Datum(row.null, parent, fields, row.stored), e)

            # rewritten tree: the cast's node gives its function (funcid): only a cast to
            # time or timetz gives NULL from a value, an infinite timestamp
            # (NULL_FROM_INFINITY). Until then, any cast that runs a function may (a
            # FuncExpr cast is a call, below)
            case CoerceViaIO(arg=this) | ArrayCoerceExpr(arg=this):
                return self.opaque(self.eval(this).null | ctx.fresh(Kind.MAYBE), e)

            case CollateExpr(arg=this):
                return self.eval(this)

            case ArrayExpr() | SubLink(subLinkType=SubLinkType.ARRAY_SUBLINK):
                return self.opaque(ctx.false, e)

            case SQLValueFunction(op=op) if op in DATETIME:
                return self.opaque(ctx.false, e)

            # this block should stay here
            # rewritten tree: the call's routine (FuncExpr.funcid, Aggref.aggfnoid):
            # count(...) and now() are never NULL (NEVER_NULL_CALLS)
            case FuncExpr() | Aggref() | WindowFunc():
                return self.opaque(self._func(e), e)

            case _:
                return self.opaque(ctx.fresh(Kind.MAYBE), e)

    def _row(self, e: RowExpr, args: Sequence[Expr]) -> Datum:
        """
        ROW(...): a row, never NULL itself, whose fields are its arguments. ROW(...)::t
        holds one argument per attribute of t, a NULL constant at each dropped one
        (coerce_record_to_complex): its live fields are the arguments at their attribute
        numbers (_null_test says what the NULL constants do), each of its field's type
        already, PostgreSQL's cast written on it. An untyped ROW(...) is a record, its
        fields f1, f2... by position
        """
        ctx = self.ctx
        cols = [self.eval(a).datum for a in args]
        match self.catalog.type_of(e):
            # a view keeps ROW(...)::t as written: an attribute t gained since (ALTER
            # TYPE t ADD ATTRIBUTE) has no argument, and PostgreSQL fills it with NULL
            # (ExecInitExprRec); its IS NOT NULL then depends on whether the planner
            # folds the row or splits the test per argument: maybe NULL (H.79)
            case Composite() as t:
                fields = tuple(
                    cols[n - 1]
                    if n <= len(cols)
                    else Datum.fresh(ctx.fresh(Kind.MAYBE), ft, ctx)
                    for n, (_, ft) in zip(t.attnums, t.fields, strict=True)
                )
                return Datum(ctx.false, t, fields)
        names = e.colnames or tuple(f"f{i}" for i in range(1, len(cols) + 1))
        t = Composite.positional(tuple(zip(names, (c.type for c in cols), strict=True)))
        return Datum(ctx.false, t, tuple(cols))

    def pred(self, e: Expr) -> Pred:
        # rewritten tree: a predicate's three-valued truth (WHERE, ON,
        # CASE WHEN). Its cases change to the tree's nodes (OpExpr, ScalarArrayOpExpr,
        # BoolExpr...)
        ctx = self.ctx
        match e:
            case BoolExpr(boolop="and", args=args):
                return reduce(Pred.__and__, map(self.pred, args or ()))

            case BoolExpr(boolop="or", args=args):
                return reduce(Pred.__or__, map(self.pred, args or ()))

            case BoolExpr(boolop="not", args=(this,)):
                return ~self.pred(this)

            case Const(constisnull=True):
                return Pred(ctx.false, ctx.false)

            # true or false: a boolean's one byte (a Datum's first or last, by the
            # machine's byte order), the others 0
            case Const(consttype=oid, constvalue=bytes() as value) if oid == BOOL_OID:
                p = Pred.binary(ctx.true)
                return p if any(value) else ~p

            case NullTest() | BooleanTest():
                return self._is(e)

            # rewritten tree: a comparison is an OpExpr, its operator (opno) one of =, <>,
            # <, >, <=, >= (COMPARISONS): self._compare_values; two rows compared are a
            # RowCompareExpr: self._compare_rows. x op ANY|ALL (array) is a
            # ScalarArrayOpExpr (opno, useOr), x op ANY|ALL (SELECT ...) and x IN (SELECT
            # ...) a SubLink whose testexpr holds the operator: self._quantified. x LIKE
            # ANY (array): NULL when x is, an element may be NULL too

            # IS NOT DISTINCT FROM is a NOT of it, and against a NULL constant a NullTest
            # (make_nulltest_from_distinct). NULLs compare as values; two values by the
            # operator (opno), which PostgreSQL's own never leave NULL but a user's may:
            # ExecEvalDistinct returns its NULL. Unknown then, until the function work
            # reads the operator
            case DistinctExpr(args=(left, right)):
                l, r = self.eval(left), self.eval(right)
                same = (l.null & r.null) | (
                    ~l.null & ~r.null & self._are_values_equal(l, r)
                )
                unknown = ~l.null & ~r.null & ctx.fresh(Kind.MAYBE)
                return Pred(~same & ~unknown, same & ~unknown)

            # rewritten tree: x [NOT] IN (a, b) is a ScalarArrayOpExpr, = ANY or <> ALL:
            # self._quantified

            case SubLink(subLinkType=SubLinkType.EXISTS_SUBLINK, subselect=query):
                sub = self._subquery(query)
                return Pred.binary(~sub.empty)

            case CaseExpr():
                return self._branches(
                    [(taken, self.pred(then)) for taken, then in self._case(e)]
                )

            case CoalesceExpr(args=args):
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
        # two values equal, rows field by field (NULLIF, CASE x WHEN v): PostgreSQL
        # expands ROW(a, b) = ROW(c, d) and IS DISTINCT FROM itself
        match l, r:
            # two ROW(...)s of known fields: each pair IS NOT DISTINCT
            case (
                Value(key=RowExpr(args=lk), datum=Datum(type=Composite())),
                Value(key=RowExpr(args=rk), datum=Datum(type=Composite())),
            ):
                return self.ctx.all(
                    self._not_distinct(x, y)
                    for x, y in zip(lk or (), rk or (), strict=True)
                )

            # rows of known fields: their NULL fields alike, the values a fact
            case (
                Value(datum=Datum(type=Composite())),
                Value(datum=Datum(type=Composite())),
            ):
                ln, rn = l.datum.nulls, r.datum.nulls
                same_nulls = self.ctx.all(
                    (nl & nr) | (~nl & ~nr) for nl, nr in zip(ln, rn)
                )
                return same_nulls & self.notebook.compare("=", l.key, r.key)

            case _:
                return self.notebook.compare("=", l.key, r.key)

    def _not_distinct(self, left: Expr, right: Expr) -> Formula:
        # IS [NOT] DISTINCT FROM, the tree's DistinctExpr (under a NOT)
        l, r = self.eval(left), self.eval(right)
        return (l.null & r.null) | (~l.null & ~r.null & self._are_values_equal(l, r))

    def _compare_rows(
        self, op: Comparison, largs: Sequence[Expr], rargs: Sequence[Expr]
    ) -> Pred:
        """
        row_constructor operator row_constructor (9.25.5)
        """
        # rewritten tree: ROW(a, b) < ROW(c, d), the tree's RowCompareExpr (largs,
        # rargs, its operators): the first unequal pair decides
        ctx = self.ctx
        pairs = list(
            zip(
                [self.eval(k) for k in largs],
                [self.eval(k) for k in rargs],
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
        left: Expr,
        quantifier: Quantifier,
        inner: Expr | Query,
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
            case ArrayExpr(elements=items) if not any(
                isinstance(i, (SubLink, ArrayExpr)) for i in items or ()
            ):
                l = self.eval(left)
                preds = [self._compare_values(op, l, self.eval(i)) for i in items or ()]
                return self._any(preds) if quantifier == "any" else self._all(preds)

            case Query():  # the subquery of x op ANY (SELECT ...)
                sub = self._subquery(inner)
                if is_cast_row(left):
                    return Pred.fresh(ctx)
                can_null = any(ctx.sat(sub.relation.invariant & n) for n in sub.nulls)
                match self.eval(left):
                    # a written ROW(...): one NULL-ness per field
                    case Value(key=RowExpr(), datum=Datum(type=Composite()) as row):
                        lnulls = list(row.nulls)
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

    def _is(self, e: NullTest | BooleanTest) -> Pred:
        # IS [NOT] NULL, TRUE, FALSE, UNKNOWN
        match e:
            case BooleanTest(arg=left, booltesttype=test):  # IS [NOT] TRUE...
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

            # the value itself, whatever its type, when not argisrow: x IS DISTINCT FROM
            # NULL is a NullTest on x (make_nulltest_from_distinct), and
            # ROW(NULL, NULL)::pair IS NOT DISTINCT FROM NULL is false
            case NullTest(arg=left, nulltesttype=test, argisrow=False):
                null = self.eval(left).null
                return Pred.binary(~null if test is NullTestType.IS_NOT_NULL else null)

            case NullTest(arg=left, nulltesttype=test):
                negate = test is NullTestType.IS_NOT_NULL
                return Pred.binary(self._null_test(self.eval(left), negate))

    def _null_test(self, value: Value, negate: bool) -> Formula:
        """
        a row's IS NULL, or IS NOT NULL when negate (NullTest.argisrow). A row IS NULL
        when it is NULL or all its fields are, IS NOT NULL when it isn't and none of its
        fields is: ROW(1, NULL) is neither. A row whose fields aren't known (a record from
        a call): whether they are all NULL, or none, is unknown
        """
        row, ctx = value.datum, self.ctx
        if not isinstance(row.type, Composite):
            known = ctx.fresh(Kind.TRUTH)
            return ~row.null & known if negate else row.null | known
        if not negate:
            return row.null | ctx.all(row.nulls)
        not_null = ~row.null & ctx.all(~f for f in row.nulls)
        # ROW(...)::t's NULL constant at an attribute dropped from t (H.57): the planner
        # folds a ROW of constants into one row value, whose test skips the dropped
        # attribute; it splits any other ROW's test per argument, where that NULL makes
        # IS NOT NULL false (eval_const_expressions). A call or a $n may fold, and so
        # may a column: the planner first pulls up a subquery, a view or a WITH query,
        # and expands a virtual generated column, so `ROW(s.a, s.b)::t IS NOT NULL`
        # over FROM (SELECT 1 AS a, 2 AS b) s is true (subquery_planner, H.79)
        match value.key:
            case RowExpr(args=tuple() as args) if len(args) > len(row.type.fields):
                if all(isinstance(a, Const) for a in args):
                    return not_null
                return not_null & ctx.fresh(Kind.TRUTH)
        return not_null

    def _branches(self, paths: Sequence[tuple[Formula, Pred]]) -> Pred:
        """the Pred of the branch that is taken; no branch taken is NULL"""
        # rewritten tree: the truth of the branch taken (CASE, COALESCE
        # in a predicate)
        return Pred(
            self.ctx.any(taken & p.t for taken, p in paths),
            self.ctx.any(taken & p.f for taken, p in paths),
        )

    def _case(self, expr: CaseExpr) -> Sequence[tuple[Formula, Expr]]:
        """
        each arm with the condition to take it. In CASE x WHEN v, x is evaluated once and
        compared to each v with = (Postgres compares rows there as composite values):
        PostgreSQL writes each WHEN as x = v, x read there as a CaseTestExpr
        (transformCaseExpr)
        """
        xv = None if expr.arg is None else self.eval(expr.arg)
        paths, none_taken = [], self.ctx.true
        for i in expr.args or ():  # CaseWhen
            match i.expr:
                case OpExpr(args=(_, v)) if xv is not None:
                    t, _ = self._compare_values("=", xv, self.eval(v))
                case _:
                    t, _ = self.pred(i.expr)
            paths.append((none_taken & t, i.result))
            none_taken &= ~t
        # defresult is always there: a NULL constant without ELSE
        paths.append((none_taken, expr.defresult))
        return paths

    def _coalesce(self, items: Sequence[Expr]) -> Pred:
        """the first argument that isn't NULL decides"""
        # rewritten tree: COALESCE in a predicate: the first argument
        # that isn't NULL decides
        paths, null_so_far = [], self.ctx.true
        for item in items:
            p = self.pred(item)
            paths.append((null_so_far & ~p.as_null, p))
            null_so_far &= p.as_null
        return self._branches(paths)

    def _func(self, e: Expr):
        # rewritten tree: a call is maybe NULL until the function work
        # (the tree names its routine: funcid)
        return self.ctx.fresh(Kind.MAYBE)

    def _subquery(self, expr: Query):
        # rewritten tree: a SubLink's query (a Query in the tree)
        # analysed one level down; it may be empty, its invariant added for when it
        # isn't
        sub = self.env.analyzer.subquery(expr, self.env)
        self.env.analyzer.side.append((~sub.empty).implies(sub.relation.invariant))
        return sub
