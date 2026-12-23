from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass
from functools import reduce
from typing import cast

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Formula, Kind
from sqlforge.inference.structures.datum import Datum
from sqlforge.inference.structures.eval import Pred, Value
from sqlforge.inference.structures.relation import Subquery
from sqlforge.inference.structures.shape import Composite
from sqlforge.introspection.structures import Operator
from sqlforge.tree.enums import (
    BoolTestType,
    CompareType,
    NullTestType,
    ParamKind,
    SQLValueFunctionOp,
    SubLinkType,
)
from sqlforge.tree.nodefuncs import BOOL_OID
from sqlforge.tree.nodes import *

from .env import Env
from .notebook import PRED, Notebook


@dataclass(frozen=True, slots=True)
class Evaluator:
    env: Env
    sub: Subquery | None = None
    caseval: Value | None = None

    @property
    def ctx(self):
        return self.env.analyzer.ctx

    @property
    def notebook(self) -> Notebook:
        return self.env.analyzer.notebook

    @property
    def catalog(self) -> Catalog:
        return self.env.analyzer.catalog

    def from_null(self, null: Formula, e: Expr) -> Value:
        """e's value, known only by its NULL: a composite's fields each maybe NULL"""
        return Value(Datum.from_null(null, self.catalog.shape_of(e), self.ctx), e)

    def eval(self, e: Expr) -> Value:
        ctx = self.ctx

        match e:
            case Var(varno=n, varattno=0, varlevelsup=up):
                return Value(self.env.item(n, up), e)

            case Var(varno=n, varattno=attno, varlevelsup=up) if attno < 0:
                return self.from_null(self.env.item(n, up).null, e)

            case Var(varno=n, varattno=attno, varlevelsup=up):
                return Value(self.env.item(n, up).field(attno), e)

            # a field of a row. A record a call returns (OUT parameters) has no layout
            # the catalog knows: its field is of the node's type (resulttype), its
            # NULL unknown
            case FieldSelect(arg=arg, fieldnum=attnum):
                row = self.eval(arg).datum
                match row.shape:
                    case Composite():
                        return Value(row.field(attnum), e)
                    case _:
                        return self.from_null(row.null | ctx.fresh(Kind.MAYBE), e)

            case RowExpr(args=args):
                return Value(self._row(e, args or ()), e)

            # the statement's own parameter, $n: NULL by the same variable at each use
            case Param(paramkind=ParamKind.PARAM_EXTERN, paramid=n):
                return self.from_null(ctx.param(n), e)

            # a constant of its type (consttype), NULL too: a row's fields are its
            # type's, each maybe NULL ('(,)'::pair IS NULL is true), a NULL's too:
            # PostgreSQL types a set operation's NULL side with the other side's row
            # type, and in SELECT NULL UNION ALL SELECT ROW(NULL, NULL)::pair the row
            # side IS NULL as well
            case Const(constisnull=isnull):
                return self.from_null(ctx.true if isnull else ctx.false, e)

            # a scalar subquery: its one column, NULL when it has no row too
            case SubLink(subLinkType=SubLinkType.EXPR_SUBLINK, subselect=query):
                sub = self._subquery(query)
                c = sub.relation.columns[0]
                return Value(Datum(sub.scalar_null, c.shape, c.fields, c.stored), e)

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
                return self.from_null(ctx.all(self.eval(x).null for x in args or ()), e)

            # NULLIF(l, r): l itself, or NULL when l = r. The operator (opno, the type's
            # =) is never called on a NULL: a NULL l gives NULL, a NULL r gives l
            # (EEOP_NULLIF)
            case NullIfExpr(opno=opno, inputcollid=coll, args=(left, right)):
                l, r = self.eval(left), self.eval(right)
                equal = self._compare(opno, coll, l, r).t
                null = l.null | (~l.null & ~r.null & equal)
                d = l.datum
                return Value(Datum(null, d.shape, d.fields, d.stored), e)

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
                return self.from_null(ctx.false, e)

            # a boolean pred() reads (AND, OR, NOT, IS DISTINCT FROM, a btree comparison,
            # x op ANY|ALL, a row comparison): NULL when its truth is unknown. pred()'s
            # last case evaluates the expression: any other boolean operator or call
            # (a LIKE b) waits for the function work, or the two would call each other
            case (
                BoolExpr()
                | DistinctExpr()
                | RowCompareExpr()
                | SubLink(
                    subLinkType=SubLinkType.ANY_SUBLINK
                    | SubLinkType.ALL_SUBLINK
                    | SubLinkType.ROWCOMPARE_SUBLINK
                )
            ):
                return self.from_null(self.pred(e).as_null, e)

            case OpExpr(opno=opno) | ScalarArrayOpExpr(opno=opno) if (
                opno in self.catalog.btree
            ):
                return self.from_null(self.pred(e).as_null, e)

            # in x op ANY (SELECT ...)'s test, the subquery's column paramid (from 1),
            # of the row being compared (ExecScanSubPlan loads the row into the params)
            case Param(paramkind=ParamKind.PARAM_SUBLINK, paramid=n):
                if self.sub is None:
                    raise AssertionError()
                return Value(self.sub.relation.columns[n - 1], e)

            # in CASE x WHEN v's test x = v, x: the CASE evaluates it once and its tests
            # read it (ExecInitExprRec's T_CaseExpr, caseval), keyed by x's expression
            case CaseTestExpr() if self.caseval is not None:
                return self.caseval

            # rewritten tree: an operator is an OpExpr, a call a FuncExpr, its routine by OID
            # (opno, funcid). NULL when an operand is, for the strict ones: -x, ~x, +x,
            # a + b, power(a, b); a || b only when a side is NULL, an array or jsonb side
            # aside. The function work: a rule by symbol is wrong for a user's +

            # a cast to a domain declared NOT NULL, or over one, is never NULL: its NOT
            # NULL check raises on a NULL (ExecInitCoerceToDomain; load_domaintype_info
            # collects the constraints of the domains under it too). The cast only: a
            # stored column of the domain can still hold a NULL (findings H.77)
            case CoerceToDomain(arg=this, resulttype=oid) if (
                self.catalog.domain_not_null(oid)
            ):
                d = self.eval(this).datum
                return Value(Datum(ctx.false, d.shape, d.fields, d.stored), e)

            # a cast that runs no function keeps the value: to a binary compatible type
            # (varchar to text), to a domain (its CHECK fails, never NULLs). A domain
            # over a row type and its base are one Composite: the value keeps its fields
            case RelabelType(arg=this) | CoerceToDomain(arg=this):
                return Value(self.eval(this).datum, e)

            # a child table's row read as its parent's (inheritance, a typed table,
            # coerce_type): the same row, the parent's fields taken from it by name, as
            # an inherited column keeps its name and its type. Both are tables' row
            # types, which the catalog holds
            case ConvertRowtypeExpr(arg=this):
                row = self.eval(this).datum
                child = cast(Composite, row.shape)
                parent = cast(Composite, self.catalog.shape_of(e))
                by_name = dict(zip((n for n, _ in child.fields), row.fields))
                fields = tuple(by_name[n] for n, _ in parent.fields)
                return Value(Datum(row.null, parent, fields, row.stored), e)

            # a cast through text (x::text, a text column cast to numeric): x's output
            # function, then the type's input function. NULL exactly when x is: the
            # executor's step takes no NULL from either function, and a text the input
            # function refuses raises (EEOP_IOCOERCE). An array's cast (a::int8[]) is
            # NULL exactly when the array is, each element cast (ExecEvalArrayCoerce)
            case CoerceViaIO(arg=this) | ArrayCoerceExpr(arg=this):
                return self.from_null(self.eval(this).null, e)

            case CollateExpr(arg=this):
                return self.eval(this)

            case ArrayExpr() | SubLink(subLinkType=SubLinkType.ARRAY_SUBLINK):
                return self.from_null(ctx.false, e)

            # CURRENT_DATE, CURRENT_USER, SESSION_USER, CURRENT_CATALOG...: never NULL;
            # CURRENT_SCHEMA is NULL when no schema of the search path exists
            # (ExecEvalSQLValueFunction)
            case SQLValueFunction(op=op) if (
                op != SQLValueFunctionOp.SVFOP_CURRENT_SCHEMA
            ):
                return self.from_null(ctx.false, e)

            # this block should stay here
            # rewritten tree: the call's routine (FuncExpr.funcid, Aggref.aggfnoid):
            # now() is never NULL. A cast that runs a function is a call too: of the
            # built-ins, only a cast to time or timetz gives NULL from a value (an
            # infinite timestamp)
            case FuncExpr() | Aggref() | WindowFunc():
                return self.from_null(self._func(e), e)

            case _:
                return self.from_null(ctx.fresh(Kind.MAYBE), e)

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
        match self.catalog.shape_of(e):
            # a view keeps ROW(...)::t as written: an attribute t gained since (ALTER
            # TYPE t ADD ATTRIBUTE) has no argument, and PostgreSQL fills it with NULL
            # (ExecInitExprRec); its IS NOT NULL then depends on whether the planner
            # folds the row or splits the test per argument: maybe NULL (H.79)
            case Composite() as t:
                fields = tuple(
                    cols[n - 1]
                    if n <= len(cols)
                    else Datum.from_null(ctx.fresh(Kind.MAYBE), ft, ctx)
                    for n, (_, ft) in zip(t.attnums, t.fields, strict=True)
                )
                return Datum(ctx.false, t, fields)
        names = e.colnames or tuple(f"f{i}" for i in range(1, len(cols) + 1))
        t = Composite.positional(
            tuple(zip(names, (c.shape for c in cols), strict=True))
        )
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

            # a comparison: a = b, a < b, a <> b, BETWEEN's two, x IN (a, b) with a column
            # among a, b. An OpExpr of a btree comparison or its negator, NULL exactly when
            # an operand is (btree treats all its operators as strict), true or false by
            # the facts of its family's order
            case OpExpr(opno=opno, inputcollid=coll, args=(left, right)) if (
                opno in self.catalog.btree
            ):
                return self._compare(opno, coll, self.eval(left), self.eval(right))

            # x op ANY|ALL (array), x [NOT] IN (1, 2) (= ANY, <> ALL), for a btree
            # comparison. x LIKE ANY (array) waits for the function work
            case ScalarArrayOpExpr(opno=opno, args=(left, right)) if (
                opno in self.catalog.btree
            ):
                return self._quantified(e, left, right)

            case RowCompareExpr():
                return self._row_compare(e)

            # x op ANY (SELECT ...) (x IN (SELECT ...) is = ANY), x op ALL (SELECT ...),
            # (x, y) op (SELECT a, b): the test (testexpr) compares x with a row of the
            # subquery, its columns PARAM_SUBLINK params. ANY ORs the rows' answers, ALL
            # ANDs them; no row gives false (ANY), true (ALL) or NULL (ROWCOMPARE, one
            # row at most) (ExecScanSubPlan). One row stands for the one that decides
            # (true, else NULL, else false for ANY): a row the subquery may give, its
            # invariant added by _subquery, as for a scalar subquery
            case SubLink(
                subLinkType=(
                    SubLinkType.ANY_SUBLINK
                    | SubLinkType.ALL_SUBLINK
                    | SubLinkType.ROWCOMPARE_SUBLINK
                ) as kind,
                testexpr=test,
                subselect=query,
            ) if test is not None:
                sub = self._subquery(query)
                p = Evaluator(self.env, sub, self.caseval).pred(test)
                match kind:
                    case SubLinkType.ANY_SUBLINK:
                        return Pred(~sub.empty & p.t, sub.empty | p.f)
                    case SubLinkType.ALL_SUBLINK:
                        return Pred(sub.empty | p.t, ~sub.empty & p.f)
                return p.when(~sub.empty)

            # a IS DISTINCT FROM b: two NULLs aren't distinct, a NULL and a value are; two
            # values are by the operator (opno, the type's =), whose NULL it returns
            # (EEOP_DISTINCT). IS NOT DISTINCT FROM is a NOT of it, and against a NULL
            # constant a NullTest (make_nulltest_from_distinct)
            case DistinctExpr(opno=opno, inputcollid=coll, args=(left, right)):
                l, r = self.eval(left), self.eval(right)
                both = l.null & r.null
                equal = self._compare(opno, coll, l, r).when(~l.null & ~r.null)
                return Pred(((l.null | r.null) & ~both) | equal.f, both | equal.t)

            case SubLink(subLinkType=SubLinkType.EXISTS_SUBLINK, subselect=query):
                sub = self._subquery(query)
                return Pred.binary(~sub.empty)

            case CaseExpr():
                return self._branches(
                    [(taken, self.pred(then)) for taken, then in self._case(e)]
                )

            case CoalesceExpr(args=args):
                return self._coalesce(args or ())

            # rewritten tree: a LIKE b, a ~ b, regexp_like(a, b)... is an OpExpr or a
            # FuncExpr whose routine (opno, funcid) is a strict predicate: known when no
            # operand is NULL (the function work)

            # rewritten tree: a boolean expression (its type) unknown here is NULL by a
            # reusable fact (the notebook's UNKNOWN), the same at each use
            case _:
                return Pred.known(
                    holds=self.notebook.holds(PRED, e),
                    known=~self.eval(e).null,
                )

    def _compare(self, opno: Oid, collation: Oid, l: Value, r: Value) -> Pred:
        """
        l op r. A btree comparison (or its <>) is NULL exactly when l or r is, and
        true or false by the notebook's facts on l and r in its family's order. Any
        other operator is unknown, NULLs included: a user's = need be neither strict
        nor reflexive (H.65)
        """
        match self.catalog.btree.get(opno):
            case Operator(family=int() as family, cmptype=CompareType() as cmptype):
                holds = self.notebook.compare(
                    (family, collation), cmptype, l.key, r.key
                )
            case _:
                return Pred.fresh(self.ctx)
        # PostgreSQL's own = of two rows (record_eq, record_image_eq) compares them
        # field by field, two NULL fields alike, a NULL and a value not: equal rows
        # have their NULLs at the same fields. NULLIF(ROW(1, NULL), ROW(1, 1)) is a row
        if family in (2994, 3194) and isinstance(l.datum.shape, Composite):
            alike = self.ctx.all(
                a.equiv(b) for a, b in zip(l.datum.nulls, r.datum.nulls)
            )
            match cmptype:
                case CompareType.COMPARE_EQ:
                    holds = holds & alike
                case CompareType.COMPARE_NE:
                    holds = holds | ~alike
        return Pred.known(holds, ~l.null & ~r.null)

    def _quantified(self, e: ScalarArrayOpExpr, left: Expr, right: Expr) -> Pred:
        """
        x op ANY (array) (useOr), x op ALL (array), op a btree comparison: a NULL array
        gives NULL; an empty one false (ANY) or true (ALL), even for a NULL x; else x
        against each element, ORed (ANY) or ANDed (ALL) in three-valued logic
        (ExecEvalScalarArrayOp). ARRAY[a, b] (x IN (a, b)) shows its elements. Any
        other array's are unseen: one of them stands for the one that decides, maybe
        NULL, compared by a truth of its own
        """
        ctx, x = self.ctx, self.eval(left)
        none = Pred.binary(ctx.false if e.useOr else ctx.true)
        combine = Pred.__or__ if e.useOr else Pred.__and__
        match right:
            case ArrayExpr(elements=items, multidims=False):
                each = [
                    self._compare(e.opno, e.inputcollid, x, self.eval(i))
                    for i in items or ()
                ]
                return reduce(combine, each, none)
        array = self.eval(right)
        empty, element = ctx.fresh(Kind.EMPTY), ctx.fresh(Kind.MAYBE)
        one = Pred.known(ctx.fresh(Kind.TRUTH), ~x.null & ~element)
        return self._branches([(empty, none), (~empty, one)]).when(~array.null)

    def _row_compare(self, e: RowCompareExpr) -> Pred:
        """
        (a, b) < (c, d), as the executor's one step per pair (EEOP_ROWCOMPARE_STEP): a
        NULL in the pair gives NULL, a pair that isn't equal decides by its operator, an
        equal one hands over to the next pair. Past the last, all equal: true for <=
        and >=, false for < and > (EEOP_ROWCOMPARE_FINAL). Read from the last pair back.
        Each operator is a btree comparison (make_row_comparison_op)
        """
        ties = e.cmptype in (CompareType.COMPARE_LE, CompareType.COMPARE_GE)
        rest = Pred.binary(self.ctx.true if ties else self.ctx.false)
        pairs = zip(
            e.opnos or (),
            e.inputcollids or (),
            e.largs or (),
            e.rargs or (),
            strict=True,
        )
        for opno, coll, left, right in reversed(list(pairs)):
            c = self.catalog.btree[opno]
            l, r = self.eval(left), self.eval(right)
            order, known = (cast(Oid, c.family), coll), ~l.null & ~r.null
            equal = self.notebook.compare(order, CompareType.COMPARE_EQ, l.key, r.key)
            decides = self.notebook.compare(
                order, cast(CompareType, c.cmptype), l.key, r.key
            )
            rest = Pred(
                known & ((equal & rest.t) | (~equal & decides)),
                known & ((equal & rest.f) | (~equal & ~decides)),
            )
        return rest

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
        if not isinstance(row.shape, Composite):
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
            case RowExpr(args=tuple() as args) if len(args) > len(row.shape.fields):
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
        each arm with the condition to take it: the first test that is true. In CASE x
        WHEN v, x is evaluated once and each test is PostgreSQL's x = v, with the = the
        parser found (a user's too), x read there as a CaseTestExpr (transformCaseExpr)
        """
        tests = self
        if expr.arg is not None:
            tests = Evaluator(self.env, self.sub, self.eval(expr.arg))
        paths, none_taken = [], self.ctx.true
        for i in expr.args or ():  # CaseWhen
            t, _ = tests.pred(i.expr)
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
        match e:
            # count(x), count(*) (2147, 2803, pg_proc.dat): its state starts at 0 and
            # only grows, with no final function (pg_aggregate.dat), so 0 over no row;
            # "except for count, these functions return a null value when no rows are
            # selected" (the docs' aggregate functions). As a window function, 0 over an
            # empty frame
            case Aggref(aggfnoid=oid) | WindowFunc(winfnoid=oid) if oid in (2147, 2803):
                return self.ctx.false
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
