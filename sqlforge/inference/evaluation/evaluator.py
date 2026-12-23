from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass
from functools import reduce
from typing import cast

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Formula, Kind
from sqlforge.inference.structures.relation import Subquery
from sqlforge.inference.structures.value import (
    Array,
    Boolean,
    Composite,
    Opaque,
    Operand,
    Record,
    Value,
    ite,
    lift,
)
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
    caseval: Operand | None = None

    @property
    def ctx(self):
        return self.env.analyzer.ctx

    @property
    def notebook(self) -> Notebook:
        return self.env.analyzer.notebook

    @property
    def catalog(self) -> Catalog:
        return self.env.analyzer.catalog

    def to_value(self, null: Formula, e: Expr) -> Value:
        return lift(null, self.catalog.shape_of(e), self.ctx)

    def to_operand(self, e: Expr) -> Operand:
        if isinstance(e, CaseTestExpr) and self.caseval is not None:
            return self.caseval
        return Operand(self.eval(e), e)

    def eval(self, e: Expr) -> Value:
        ctx = self.ctx

        match e:
            case Var(varno=n, varattno=0, varlevelsup=up):
                return self.env.item(n, up)

            case Var(varno=n, varattno=attno, varlevelsup=up) if attno < 0:
                return self.to_value(self.env.item(n, up).null, e)

            case Var(varno=n, varattno=attno, varlevelsup=up):
                return self.env.item(n, up).field(attno)

            # a field of a row. A record a call returns (OUT parameters) has no layout
            # the catalog knows: its field is of the node's type (resulttype), its
            # NULL unknown
            case FieldSelect(arg=arg, fieldnum=attnum):
                row = self.eval(arg)
                match row:
                    case Record():
                        return row.field(attnum)
                    case _:
                        return self.to_value(row.null | ctx.fresh(Kind.MAYBE), e)

            case RowExpr(args=args):
                return self._row(e, args or ())

            # the statement's own parameter, $n: NULL by the same variable at each use
            case Param(paramkind=ParamKind.PARAM_EXTERN, paramid=n):
                return self.to_value(ctx.param(n), e)

            # a constant of its type (consttype), NULL too: a row's fields are its
            # type's, each maybe NULL ('(,)'::pair IS NULL is true), a NULL's too:
            # PostgreSQL types a set operation's NULL side with the other side's row
            # type, and in SELECT NULL UNION ALL SELECT ROW(NULL, NULL)::pair the row
            # side IS NULL as well
            case Const(constisnull=isnull):
                return self.to_value(ctx.true if isnull else ctx.false, e)

            # a scalar subquery: its one column, NULL when it has no row too
            case SubLink(subLinkType=SubLinkType.EXPR_SUBLINK, subselect=query):
                sub = self._subquery(query)
                c = sub.relation.columns[0]
                return c.null_when(sub.empty)

            # COALESCE: the first argument that isn't NULL, a row field by field; each
            # argument is of coalescetype already, PostgreSQL's cast written on it
            # (transformCoalesceExpr)
            case CoalesceExpr(args=args):
                options = [self.eval(x) for x in args or ()]
                col = options[-1]
                for option in reversed(options[:-1]):
                    col = ite(~option.null, option, col)
                return col

            # GREATEST, LEAST: NULL when all are; which argument wins depends on the values
            case MinMaxExpr(args=args):
                return self.to_value(ctx.all(self.eval(x).null for x in args or ()), e)

            # NULLIF(l, r): l itself, or NULL when l = r. The operator (opno, the type's
            # =) is never called on a NULL: a NULL l gives NULL, a NULL r gives l
            # (EEOP_NULLIF)
            case NullIfExpr(opno=opno, inputcollid=coll, args=(left, right)):
                l, r = self.to_operand(left), self.to_operand(right)
                equal = self._compare(opno, coll, l, r).t
                return l.value.null_when(~r.null & equal)

            # CASE: the arm taken, a row field by field; each arm is of casetype already,
            # PostgreSQL's cast written on it (transformCaseExpr)
            case CaseExpr():
                arms = [(taken, self.eval(x)) for taken, x in self._case(e)]
                col = arms[-1][1]
                for taken, arm in reversed(arms[:-1]):
                    col = ite(taken, arm, col)
                return col

            # a test, true or false whatever it reads: never NULL
            case (
                NullTest()
                | BooleanTest()
                | SubLink(subLinkType=SubLinkType.EXISTS_SUBLINK)
            ):
                return self.to_value(ctx.false, e)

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
                return self.to_value(self.pred(e).null, e)

            case OpExpr(opno=opno) | ScalarArrayOpExpr(opno=opno) if (
                opno in self.catalog.btree
            ):
                return self.to_value(self.pred(e).null, e)

            # in x op ANY (SELECT ...)'s test, the subquery's column paramid (from 1),
            # of the row being compared (ExecScanSubPlan loads the row into the params)
            case Param(paramkind=ParamKind.PARAM_SUBLINK, paramid=n):
                if self.sub is None:
                    raise AssertionError()
                return self.sub.relation.columns[n - 1]

            # in CASE x WHEN v's test x = v, x: the CASE evaluates it once and its tests
            # read it (ExecInitExprRec's T_CaseExpr, caseval)
            case CaseTestExpr() if self.caseval is not None:
                return self.caseval.value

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
                # the check is on the value itself: a row's fields keep their NULLs. A
                # NULL boolean raises, so where it was NULL there is no row, and false
                # is as good as anything
                match self.eval(this):
                    case Boolean(t=t):
                        return Boolean.binary(t)
                    case Record() as row:
                        return Record(row.shape, ctx.false, row.fields, row.stored)
                    case Array() as a:
                        return Array(a.shape, ctx.false)
                    case Opaque():
                        return Opaque(ctx.false)

            # a cast that runs no function keeps the value: to a binary compatible type
            # (varchar to text), to a domain (its CHECK fails, never NULLs). A domain
            # over a row type and its base are one Composite: the value keeps its fields
            case RelabelType(arg=this) | CoerceToDomain(arg=this):
                return self.eval(this)

            # a child table's row read as its parent's (inheritance, a typed table,
            # coerce_type): the same row, the parent's fields taken from it by name, as
            # an inherited column keeps its name and its type. Both are tables' row
            # types, which the catalog holds
            case ConvertRowtypeExpr(arg=this):
                row = cast(Record, self.eval(this))
                parent = cast(Composite, self.catalog.shape_of(e))
                by_name = dict(zip((n for n, _ in row.shape.fields), row.fields))
                fields = tuple(by_name[n] for n, _ in parent.fields)
                return Record(parent, row.null, fields, row.stored)

            # a cast through text (x::text, a text column cast to numeric): x's output
            # function, then the type's input function. NULL exactly when x is: the
            # executor's step takes no NULL from either function, and a text the input
            # function refuses raises (EEOP_IOCOERCE). An array's cast (a::int8[]) is
            # NULL exactly when the array is, each element cast (ExecEvalArrayCoerce)
            case CoerceViaIO(arg=this) | ArrayCoerceExpr(arg=this):
                return self.to_value(self.eval(this).null, e)

            case CollateExpr(arg=this):
                return self.eval(this)

            case ArrayExpr() | SubLink(subLinkType=SubLinkType.ARRAY_SUBLINK):
                return self.to_value(ctx.false, e)

            # CURRENT_DATE, CURRENT_USER, SESSION_USER, CURRENT_CATALOG...: never NULL;
            # CURRENT_SCHEMA is NULL when no schema of the search path exists
            # (ExecEvalSQLValueFunction)
            case SQLValueFunction(op=op) if (
                op != SQLValueFunctionOp.SVFOP_CURRENT_SCHEMA
            ):
                return self.to_value(ctx.false, e)

            # this block should stay here
            # rewritten tree: the call's routine (FuncExpr.funcid, Aggref.aggfnoid):
            # now() is never NULL. A cast that runs a function is a call too: of the
            # built-ins, only a cast to time or timetz gives NULL from a value (an
            # infinite timestamp)
            case FuncExpr() | Aggref() | WindowFunc():
                return self.to_value(self._func(e), e)

            case _:
                return self.to_value(ctx.fresh(Kind.MAYBE), e)

    def _row(self, e: RowExpr, args: Sequence[Expr]) -> Record:
        """
        ROW(...): a row, never NULL itself, whose fields are its arguments. ROW(...)::t
        holds one argument per attribute of t, a NULL constant at each dropped one
        (coerce_record_to_complex): its live fields are the arguments at their attribute
        numbers (_null_test says what the NULL constants do), each of its field's type
        already, PostgreSQL's cast written on it. An untyped ROW(...) is a record, its
        fields f1, f2... by position
        """
        ctx = self.ctx
        cols = [self.eval(a) for a in args]
        match self.catalog.shape_of(e):
            # a view keeps ROW(...)::t as written: an attribute t gained since (ALTER
            # TYPE t ADD ATTRIBUTE) has no argument, and PostgreSQL fills it with NULL
            # (ExecInitExprRec); its IS NOT NULL then depends on whether the planner
            # folds the row or splits the test per argument: maybe NULL (H.79)
            case Composite() as t:
                fields = tuple(
                    cols[n - 1]
                    if n <= len(cols)
                    else lift(ctx.fresh(Kind.MAYBE), s, ctx)
                    for n, (_, s) in zip(t.attnums, t.fields, strict=True)
                )
                return Record(t, ctx.false, fields)
        names = e.colnames or tuple(f"f{i}" for i in range(1, len(cols) + 1))
        t = Composite.positional(
            tuple(zip(names, (c.shape for c in cols), strict=True))
        )
        return Record(t, ctx.false, tuple(cols))

    def pred(self, e: Expr) -> Boolean:
        # rewritten tree: a predicate's three-valued truth (WHERE, ON,
        # CASE WHEN). Its cases change to the tree's nodes (OpExpr, ScalarArrayOpExpr,
        # BoolExpr...)
        ctx = self.ctx
        match e:
            case BoolExpr(boolop="and", args=args):
                return reduce(Boolean.__and__, map(self.pred, args or ()))

            case BoolExpr(boolop="or", args=args):
                return reduce(Boolean.__or__, map(self.pred, args or ()))

            case BoolExpr(boolop="not", args=(this,)):
                return ~self.pred(this)

            case Const(constisnull=True):
                return Boolean(ctx.false, ctx.false)

            # true or false: a boolean's one byte (a Datum's first or last, by the
            # machine's byte order), the others 0
            case Const(consttype=oid, constvalue=bytes() as value) if oid == BOOL_OID:
                p = Boolean.binary(ctx.true)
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
                return self._compare(
                    opno, coll, self.to_operand(left), self.to_operand(right)
                )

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
                        return Boolean(~sub.empty & p.t, sub.empty | p.f)
                    case SubLinkType.ALL_SUBLINK:
                        return Boolean(sub.empty | p.t, ~sub.empty & p.f)
                return p.null_when(sub.empty)

            # a IS DISTINCT FROM b: two NULLs aren't distinct, a NULL and a value are; two
            # values are by the operator (opno, the type's =), whose NULL it returns
            # (EEOP_DISTINCT). IS NOT DISTINCT FROM is a NOT of it, and against a NULL
            # constant a NullTest (make_nulltest_from_distinct)
            case DistinctExpr(opno=opno, inputcollid=coll, args=(left, right)):
                l, r = self.to_operand(left), self.to_operand(right)
                both = l.null & r.null
                equal = self._compare(opno, coll, l, r).null_when(l.null | r.null)
                return Boolean(((l.null | r.null) & ~both) | equal.f, both | equal.t)

            case SubLink(subLinkType=SubLinkType.EXISTS_SUBLINK, subselect=query):
                sub = self._subquery(query)
                return Boolean.binary(~sub.empty)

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
                holds = self.notebook.holds(PRED, e)
                return Boolean.binary(holds).null_when(self.eval(e).null)

    def _compare(self, opno: Oid, collation: Oid, l: Operand, r: Operand) -> Boolean:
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
                return Boolean.fresh(self.ctx)
        # PostgreSQL's own = of two rows (record_eq, record_image_eq) compares them
        # field by field, two NULL fields alike, a NULL and a value not: equal rows
        # have their NULLs at the same fields. NULLIF(ROW(1, NULL), ROW(1, 1)) is a row.
        # Both sides must show their fields: a record a call returns is opaque, and
        # its = says nothing the engine can read
        match l.value, r.value:
            case Record() as lrow, Record() as rrow if family in (2994, 3194):
                alike = self.ctx.all(a.equiv(b) for a, b in zip(lrow.nulls, rrow.nulls))
                match cmptype:
                    case CompareType.COMPARE_EQ:
                        holds = holds & alike
                    case CompareType.COMPARE_NE:
                        holds = holds | ~alike
        return Boolean.binary(holds).null_when(l.null | r.null)

    def _quantified(self, e: ScalarArrayOpExpr, left: Expr, right: Expr) -> Boolean:
        """
        x op ANY (array) (useOr), x op ALL (array), op a btree comparison: a NULL array
        gives NULL; an empty one false (ANY) or true (ALL), even for a NULL x; else x
        against each element, ORed (ANY) or ANDed (ALL) in three-valued logic
        (ExecEvalScalarArrayOp). ARRAY[a, b] (x IN (a, b)) shows its elements. Any
        other array's are unseen: one of them stands for the one that decides, maybe
        NULL, compared by a truth of its own
        """
        ctx, x = self.ctx, self.to_operand(left)
        none = Boolean.binary(ctx.false if e.useOr else ctx.true)
        combine = Boolean.__or__ if e.useOr else Boolean.__and__
        match right:
            case ArrayExpr(elements=items, multidims=False):
                each = [
                    self._compare(e.opno, e.inputcollid, x, self.to_operand(i))
                    for i in items or ()
                ]
                return reduce(combine, each, none)
        array = self.eval(right)
        empty, element = ctx.fresh(Kind.EMPTY), ctx.fresh(Kind.MAYBE)
        one = Boolean.binary(ctx.fresh(Kind.TRUTH)).null_when(x.null | element)
        return self._branches([(empty, none), (~empty, one)]).null_when(array.null)

    def _row_compare(self, e: RowCompareExpr) -> Boolean:
        """
        (a, b) < (c, d), as the executor's one step per pair (EEOP_ROWCOMPARE_STEP): a
        NULL in the pair gives NULL, a pair that isn't equal decides by its operator, an
        equal one hands over to the next pair. Past the last, all equal: true for <=
        and >=, false for < and > (EEOP_ROWCOMPARE_FINAL). Read from the last pair back.
        Each operator is a btree comparison (make_row_comparison_op)
        """
        ties = e.cmptype in (CompareType.COMPARE_LE, CompareType.COMPARE_GE)
        rest = Boolean.binary(self.ctx.true if ties else self.ctx.false)
        pairs = zip(
            e.opnos or (),
            e.inputcollids or (),
            e.largs or (),
            e.rargs or (),
            strict=True,
        )
        for opno, coll, left, right in reversed(list(pairs)):
            c = self.catalog.btree[opno]
            l, r = self.to_operand(left), self.to_operand(right)
            order, known = (cast(Oid, c.family), coll), ~l.null & ~r.null
            equal = self.notebook.compare(order, CompareType.COMPARE_EQ, l.key, r.key)
            decides = self.notebook.compare(
                order, cast(CompareType, c.cmptype), l.key, r.key
            )
            rest = Boolean(
                known & ((equal & rest.t) | (~equal & decides)),
                known & ((equal & rest.f) | (~equal & ~decides)),
            )
        return rest

    def _is(self, e: NullTest | BooleanTest) -> Boolean:
        # IS [NOT] NULL, TRUE, FALSE, UNKNOWN
        match e:
            case BooleanTest(arg=left, booltesttype=test):  # IS [NOT] TRUE...
                p = self.pred(left)
                holds = {
                    BoolTestType.IS_TRUE: p.t,
                    BoolTestType.IS_NOT_TRUE: ~p.t,
                    BoolTestType.IS_FALSE: p.f,
                    BoolTestType.IS_NOT_FALSE: ~p.f,
                    BoolTestType.IS_UNKNOWN: p.null,
                    BoolTestType.IS_NOT_UNKNOWN: ~p.null,
                }[test]
                return Boolean.binary(holds)

            # the value itself, whatever its type, when not argisrow: x IS DISTINCT FROM
            # NULL is a NullTest on x (make_nulltest_from_distinct), and
            # ROW(NULL, NULL)::pair IS NOT DISTINCT FROM NULL is false
            case NullTest(arg=left, nulltesttype=test, argisrow=False):
                null = self.eval(left).null
                return Boolean.binary(
                    ~null if test is NullTestType.IS_NOT_NULL else null
                )

            case NullTest(arg=left, nulltesttype=test):
                negate = test is NullTestType.IS_NOT_NULL
                return Boolean.binary(self._null_test(left, negate))

    def _null_test(self, e: Expr, negate: bool) -> Formula:
        """
        a row's IS NULL, or IS NOT NULL when negate (NullTest.argisrow). A row IS NULL
        when it is NULL or all its fields are, IS NOT NULL when it isn't and none of its
        fields is: ROW(1, NULL) is neither. A row whose fields aren't known (a record from
        a call): whether they are all NULL, or none, is unknown
        """
        row, ctx = self.eval(e), self.ctx
        if not isinstance(row, Record):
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
        match e:
            case RowExpr(args=tuple() as args) if len(args) > len(row.shape.fields):
                if all(isinstance(a, Const) for a in args):
                    return not_null
                return not_null & ctx.fresh(Kind.TRUTH)
        return not_null

    def _branches(self, paths: Sequence[tuple[Formula, Boolean]]) -> Boolean:
        """the Pred of the branch that is taken; no branch taken is NULL"""
        # rewritten tree: the truth of the branch taken (CASE, COALESCE
        # in a predicate)
        return Boolean(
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
            tests = Evaluator(self.env, self.sub, self.to_operand(expr.arg))
        paths, none_taken = [], self.ctx.true
        for i in expr.args or ():  # CaseWhen
            b = tests.pred(i.expr)
            paths.append((none_taken & b.t, i.result))
            none_taken &= ~b.t
        # defresult is always there: a NULL constant without ELSE
        paths.append((none_taken, expr.defresult))
        return paths

    def _coalesce(self, items: Sequence[Expr]) -> Boolean:
        """the first argument that isn't NULL decides"""
        # rewritten tree: COALESCE in a predicate: the first argument
        # that isn't NULL decides
        paths, null_so_far = [], self.ctx.true
        for item in items:
            p = self.pred(item)
            paths.append((null_so_far & ~p.null, p))
            null_so_far &= p.null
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
