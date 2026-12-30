from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass
from functools import cached_property, reduce
from typing import cast

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Formula, Kind
from sqlforge.inference.structures.relation import Group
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
from sqlforge.introspection.builtins import AggNull, WindowNull
from sqlforge.tree.enums import (
    BoolTestType,
    CompareType,
    FrameOption,
    JsonConstructorType,
    NullTestType,
    ParamKind,
    SQLValueFunctionOp,
    SubLinkType,
)
from sqlforge.tree.nodefuncs import BOOL_OID
from sqlforge.tree.nodes import *

from .env import Env, ProjectSet
from .functions import FEval
from .notebook import Notebook


@dataclass(frozen=True)
class Evaluator:
    env: Env
    subrow: tuple[Value, ...] = ()
    caseval: Operand | None = None

    @cached_property
    def ctx(self):
        return self.env.analyzer.ctx

    @cached_property
    def notebook(self) -> Notebook:
        return self.env.analyzer.notebook

    @cached_property
    def catalog(self) -> Catalog:
        return self.env.analyzer.catalog

    @cached_property
    def feval(self):
        return FEval(self.ctx, self.catalog)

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

            # true or false: a boolean's one byte (a Datum's first or last, by the
            # machine's byte order), the others 0
            case Const(consttype=oid, constvalue=bytes() as value) if oid == BOOL_OID:
                truth = ctx.true if any(value) else ctx.false
                return Boolean.binary(truth)

            # a constant of its type (consttype), NULL too: a row's fields are its
            # type's, each maybe NULL ('(,)'::pair IS NULL is true), a NULL's too:
            # PostgreSQL types a set operation's NULL side with the other side's row
            # type, and in SELECT NULL UNION ALL SELECT ROW(NULL, NULL)::pair the row
            # side IS NULL as well
            case Const(constisnull=isnull):
                return self.to_value(ctx.true if isnull else ctx.false, e)

            # a scalar subquery: its one column, NULL when it has no row too
            case SubLink(subLinkType=SubLinkType.EXPR_SUBLINK, subselect=query):
                sub = self.env.analyzer.subquery(query, self.env)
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
            # =) is never called on a NULL: "if either argument is NULL they can't be
            # equal", and l is returned (EEOP_NULLIF)
            case NullIfExpr(opno=opno, inputcollid=coll, args=(left, right)):
                l, r = self.to_operand(left), self.to_operand(right)
                equal = self._compare(
                    opno, coll, l, r, on_null=Boolean.binary(ctx.false)
                )
                return l.value.null_when(equal.t)

            case CaseExpr():
                return self._case(e)

            case BoolExpr(boolop="and", args=args):
                return reduce(Boolean.__and__, map(self.pred, args or ()))

            case BoolExpr(boolop="or", args=args):
                return reduce(Boolean.__or__, map(self.pred, args or ()))

            case BoolExpr(boolop="not", args=(this,)):
                return ~self.pred(this)

            # IS [NOT] NULL, IS [NOT] TRUE, FALSE, UNKNOWN: true or false, never NULL
            case NullTest():
                return Boolean.binary(self._null_test(e))

            case BooleanTest(arg=this, booltesttype=test):
                p = self.pred(this)
                holds = {
                    BoolTestType.IS_TRUE: p.t,
                    BoolTestType.IS_NOT_TRUE: ~p.t,
                    BoolTestType.IS_FALSE: p.f,
                    BoolTestType.IS_NOT_FALSE: ~p.f,
                    BoolTestType.IS_UNKNOWN: p.null,
                    BoolTestType.IS_NOT_UNKNOWN: ~p.null,
                }[test]
                return Boolean.binary(holds)

            # an operator runs its function (opfuncid) as a call (ExecInitFunc), a
            # comparison too: a = b, a < b, BETWEEN's two, x IN (a, b) with a column among
            # a, b, CASE x WHEN v's test. Any other operator is a call (below)
            case OpExpr(opretset=False, args=(left, right)):
                return self._binary(e, self.to_operand(left), self.to_operand(right))

            # x op ANY|ALL (array), x [NOT] IN (1, 2) (= ANY, <> ALL), x LIKE ANY (array)
            case ScalarArrayOpExpr(args=(left, right)):
                return self._quantified(e, left, right)

            case RowCompareExpr():
                return self._row_compare(e)

            # x op ANY (SELECT ...) (x IN (SELECT ...) is = ANY), x op ALL (SELECT ...),
            # (x, y) op (SELECT a, b): the test (testexpr) compares x with a row of the
            # subquery, its columns PARAM_SUBLINK params. ANY ORs the rows' answers, ALL
            # ANDs them; no row gives false (ANY), true (ALL) or NULL (ROWCOMPARE, one
            # row at most) (ExecScanSubPlan). One row stands for the one that decides
            # (true, else NULL, else false for ANY): any row the subquery may give, as
            # for a scalar subquery
            case SubLink(
                subLinkType=(
                    SubLinkType.ANY_SUBLINK
                    | SubLinkType.ALL_SUBLINK
                    | SubLinkType.ROWCOMPARE_SUBLINK
                ) as kind,
                testexpr=test,
                subselect=query,
            ) if test is not None:
                sub = self.env.analyzer.subquery(query, self.env)
                one = Evaluator(self.env, sub.relation.columns, self.caseval).pred(test)
                match kind:
                    case SubLinkType.ANY_SUBLINK:
                        none = Boolean.binary(ctx.false)
                    case SubLinkType.ALL_SUBLINK:
                        none = Boolean.binary(ctx.true)
                    case _:
                        none = Boolean(ctx.false, ctx.false)
                return none.ite(sub.empty, one)

            # a IS DISTINCT FROM b: two NULLs aren't distinct, a NULL and a value are; two
            # values are by the operator (opno, the type's =), whose NULL it returns
            # (EEOP_DISTINCT). IS NOT DISTINCT FROM is a NOT of it, and against a NULL
            # constant a NullTest (make_nulltest_from_distinct)
            case DistinctExpr(opno=opno, inputcollid=coll, args=(left, right)):
                l, r = self.to_operand(left), self.to_operand(right)
                # where a side is NULL, equal when both are
                return ~self._compare(
                    opno, coll, l, r, on_null=Boolean.binary(l.null & r.null)
                )

            case SubLink(subLinkType=SubLinkType.EXISTS_SUBLINK, subselect=query):
                sub = self.env.analyzer.subquery(query, self.env)
                return Boolean.binary(~sub.empty)

            # in x op ANY (SELECT ...)'s test, the subquery's column paramid (from 1),
            # of the row being compared (ExecScanSubPlan loads the row into the params)
            case Param(paramkind=ParamKind.PARAM_SUBLINK, paramid=n):
                return self.subrow[n - 1]

            # in CASE x WHEN v's test x = v, x: the CASE evaluates it once and its tests
            # read it (ExecInitExprRec's T_CaseExpr, caseval)
            case CaseTestExpr() if self.caseval is not None:
                return self.caseval.value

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

            # an aggregate over its group's rows (_aggregate), one value for each group
            # however many times it is read (Notebook.aggregate). An outer query's
            # aggregate (agglevelsup) is that query's: maybe NULL
            case Aggref(agglevelsup=0):
                return self.notebook.aggregate(e, lambda: self._aggregate(e))

            # a set-returning call: its value on each row it gives (FEval.retset_call).
            # Its arguments aren't read here: a strict one isn't called on a NULL
            # argument and gives no row (ExecMakeFunctionResultSet), so they decide its
            # rows only (gives_rows). Inside a ProjectSet node (the select list's, the
            # GROUP BY keys'), NULL where the call has no row while another call has one
            # (ExecProjectSRF): project_set
            case (
                FuncExpr(funcretset=True, funcid=fn)
                | OpExpr(opretset=True, opfuncid=fn)
            ):
                call = self.feval.retset_call(fn, e)
                # this very call, by identity: the node holds its expressions' own
                # nodes (walk yields them, decode builds one node for each occurrence,
                # and the engine never rebuilds one). FROM's generate_series(1, 3) runs in
                # no ProjectSet, though equal to one written in the select list
                if isinstance(env := self.env, ProjectSet):
                    call = call.null_when(next(~h for c, h in env.calls if c is e))
                return call

            # a call (FEval.call): lower(s), -x, a cast that runs a function (x::bigint
            # is int8(x))
            case FuncExpr(funcid=fn, args=args) | OpExpr(opfuncid=fn, args=args):
                return self.feval.call(fn, [self.eval(a) for a in args or ()], e)

            # f(x => 1)'s argument: its value, which the planner puts in its place
            case NamedArgExpr(arg=this):
                return self.eval(this)

            # a[i], j['k'], a[i:j], a fetch: NULL when the container or a subscript
            # written is, for a type whose subscript handler fetches strictly (arrays,
            # jsonb: ExecInitSubscriptingRef's fetch_strict, each handler's
            # check_subscripts); the element itself maybe: out of bounds, a NULL
            # element, a missing key (feature 12)
            case SubscriptingRef(refassgnexpr=None, refexpr=container):
                element = ctx.fresh(Kind.MAYBE)
                if not self.catalog.fetch_strict(e.refcontainertype):
                    return self.to_value(element, e)
                # a slice's bound left out (a[:2]) is None
                upper, lower = e.refupperindexpr or (), e.reflowerindexpr or ()
                inputs = (container, *upper, *lower)
                null = ctx.any(self.eval(x).null for x in inputs if x is not None)
                return self.to_value(null | element, e)

            # JSON_OBJECT(...), JSON_ARRAY(...): a value built from the arguments, even
            # NULL ones, so never NULL (ExecEvalJsonConstructor). Only as built: an
            # aggregate form runs its func, and a RETURNING type other than json or
            # jsonb runs a cast (coercion), maybe a user's function
            case JsonConstructorExpr(
                type=JsonConstructorType.JSCTOR_JSON_OBJECT
                | JsonConstructorType.JSCTOR_JSON_ARRAY,
                func=None,
                coercion=None,
            ):
                return self.to_value(ctx.false, e)

            # JSON(x), JSON_SCALAR(x): NULL exactly when x is (ExecEvalJsonConstructor;
            # JSON(x) without UNIQUE KEYS is x itself, ExecInitExprRec)
            case JsonConstructorExpr(
                type=JsonConstructorType.JSCTOR_JSON_PARSE
                | JsonConstructorType.JSCTOR_JSON_SCALAR,
                func=None,
                coercion=None,
                args=(this, *_),
            ):
                return self.to_value(self.eval(this).null, e)

            # x FORMAT JSON, JSON(x WITH UNIQUE KEYS)'s x: the value converted to its
            # format (formatted_expr), which the executor evaluates last
            case JsonValueExpr(formatted_expr=this) if this is not None:
                return self.eval(this)

            # x IS JSON: NULL when x is (ExecEvalJsonIsPredicate leaves its NULL), else
            # true or false by the text
            case JsonIsPredicate(expr=this) if this is not None:
                return self.to_value(self.eval(this).null, e)

            # JSON_VALUE(x, path), JSON_QUERY, JSON_EXISTS, a JSON_TABLE's document: NULL
            # when x or the path is (ExecInitJsonExpr's jumps to its NULL); else its ON
            # EMPTY and ON ERROR behaviours decide, maybe NULL (H.84)
            case JsonExpr(formatted_expr=this, path_spec=path) if (
                this is not None and path is not None
            ):
                null = self.eval(this).null | self.eval(path).null
                return self.to_value(null | ctx.fresh(Kind.MAYBE), e)

            case WindowFunc():
                return self._window(e)

            case Aggref():
                # an outer query's aggregate
                return self.to_value(ctx.fresh(Kind.MAYBE), e)

            # rewritten tree: the NULL of what isn't read could be one fact at each use
            # of e, kept by the notebook as a comparison's facts are, but for what is
            # volatile (feature 10)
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

    def _binary(self, e: OpExpr | ScalarArrayOpExpr, l: Operand, r: Operand) -> Value:
        """
        l op r, a call of the operator's function (FEval.call): a + b, a LIKE b, b1 = b2
        on boxes, a user's. A btree comparison (or its <>) is that call too, true or
        false on two values by the notebook's facts in its family's order, and on a NULL
        side as its function's strictness says (a user's btree family may hold one that
        isn't strict)
        """
        # one call for both readings: the answer, or a comparison's answer where a side
        # is NULL. Removed: the same call written in each branch
        call = self.feval.call(e.opfuncid, [l.value, r.value], e)
        if e.opno not in self.catalog.btree_ops:
            return call
        return self._compare(e.opno, e.inputcollid, l, r, on_null=cast(Boolean, call))

    def _aggregate(self, e: Aggref) -> Value:
        """
        an aggregate over its group's rows, the row read here standing for one of them
        (H.60): NULL when the group has none, or when no row of it brings a value
        (_no_value)
        """
        ctx = self.ctx
        args = [t.expr for t in e.args or () if not t.resjunk]
        match self.feval.aggregate_rule(self.catalog.aggregates[e.aggfnoid], len(args)):
            case None:
                return self.to_value(ctx.fresh(Kind.MAYBE), e)
            case AggNull(no_row=False):
                return self.to_value(ctx.false, e)
            case AggNull(no_values=values):
                none = self._no_value(e, args, values)
                return self.to_value(cast(Group, self.env.row).empty | none, e)

    def _window(self, e: WindowFunc) -> Value:
        ctx, args = self.ctx, list(e.args or ())
        window = (self.env.analyzer.query.windowClause or ())[e.winref - 1]
        frame = FrameOption(window.frameOptions)
        holds = not frame & _ROW_IN_FRAME
        match self.feval.window_rule(e, frame):
            # count over a frame, row_number: never NULL
            case AggNull(no_row=False) | WindowNull.NEVER:
                return self.to_value(ctx.false, e)
            # an aggregate over a frame that holds the current row: as over a group
            case AggNull(no_values=values) if holds:
                return self.to_value(self._no_value(e, args, values), e)
            case WindowNull.FRAME_ROW if holds:
                return self.to_value(self._on_some_row(args[0]), e)
            case WindowNull.PARTITION_ROW:
                return self.to_value(self._on_some_row(args[0]), e)
            # n and d are read on the current row, x on another: d outside the partition
            case WindowNull.ROW_OR_DEFAULT:
                x, n, d = args
                elsewhere = self.eval(d).null | self._on_some_row(x)
                null = self.eval(n).null | (elsewhere & ctx.fresh(Kind.MAYBE))
                return self.to_value(null, e)
            # no rule (lag(x), nth_value, stddev, a user's), or a frame that may not
            # hold the current row: maybe NULL
            case _:
                return self.to_value(ctx.fresh(Kind.MAYBE), e)

    def _no_value(
        self, e: Aggref | WindowFunc, args: Sequence[Expr], values: Sequence[int]
    ) -> Formula:
        """
        no row brings the aggregate a value, read on the row standing for its rows:
        this one doesn't (its FILTER rejects it, an argument the aggregate needs is
        NULL: a strict transition function skips it, nodeAgg.c), and maybe no other
        row does (a fresh variable)
        """
        ctx = self.ctx
        brings = ctx.all(~self.eval(args[i]).null for i in values)
        if e.aggfilter is not None:
            brings &= self.pred(e.aggfilter).t
        return ~brings & ctx.fresh(Kind.MAYBE)

    def _on_some_row(self, x: Expr) -> Formula:
        """
        maybe NULL when a row the window reads may have x NULL, else never: those rows
        are the query's, after its WHERE and GROUP BY, which the row's invariant
        describes; x can be NULL on one when the two can both hold
        """
        ctx = self.ctx
        if ctx.sat(self.env.row.invariant & self.eval(x).null):
            return ctx.fresh(Kind.MAYBE)
        return ctx.false

    def _compare(
        self, opno: Oid, collation: Oid, l: Operand, r: Operand, *, on_null: Boolean
    ) -> Boolean:
        """
        l op r as an executor step runs it. Where a side is NULL, on_null: what the
        step gives there, decided before it would call the operator, each step its
        own (EEOP_FUNCEXPR_STRICT, EEOP_DISTINCT, EEOP_NULLIF). On two values, a btree
        comparison (or its <>) is true or false by the notebook's facts on l and r in
        its family's order. Any other operator is unknown, NULL too: a user's = need
        be neither strict nor reflexive (H.65)
        """
        cmp = self.catalog.btree_ops.get(opno)
        if cmp is None:
            on_value = Boolean.fresh(self.ctx)
        else:
            holds = self.notebook.compare(
                (cmp.opfamily, collation), cmp.cmptype, l.key, r.key
            )
            # PostgreSQL's own = of two rows (record_eq, record_image_eq) compares them
            # field by field, two NULL fields alike, a NULL and a value not: equal rows
            # have their NULLs at the same fields. NULLIF(ROW(1, NULL), ROW(1, 1)) is a row.
            # Both sides must show their fields: a record a call returns is opaque, and
            # its = says nothing the engine can read
            if (
                cmp.opfamily in (2994, 3194)
                and type(l.value) == Record
                and type(r.value) == Record
            ):  # compare rows
                alike = self.ctx.all(
                    a.equiv(b) for a, b in zip(l.value.nulls, r.value.nulls)
                )
                match cmp.cmptype:
                    case CompareType.COMPARE_EQ:
                        holds = holds & alike
                    case CompareType.COMPARE_NE:
                        holds = holds | ~alike
                    case _:
                        pass
            on_value = Boolean.binary(holds)

        return on_null.ite(l.null | r.null, on_value)

    def _quantified(self, e: ScalarArrayOpExpr, left: Expr, right: Expr) -> Boolean:
        """
        x op ANY (array) (useOr), x op ALL (array): a NULL array gives NULL; an empty
        one false (ANY) or true (ALL), even for a NULL x; else x against each element,
        as l op r (_binary: a strict operator gives NULL on a NULL x or element),
        ORed (ANY) or ANDed (ALL) in three-valued logic (ExecEvalScalarArrayOp).
        ARRAY[a, b] (x IN (a, b)) shows its elements. Any other array's are unseen: one
        of them stands for the one that decides, maybe NULL, compared by a truth of
        its own
        """
        ctx, x = self.ctx, self.to_operand(left)
        none = Boolean.binary(ctx.false if e.useOr else ctx.true)
        combine = Boolean.__or__ if e.useOr else Boolean.__and__
        match right:
            case ArrayExpr(elements=items, multidims=False):
                each = (
                    cast(Boolean, self._binary(e, x, self.to_operand(i)))
                    for i in items or ()
                )
                return reduce(combine, each, none)
        array = self.eval(right)
        empty, element = ctx.fresh(Kind.EMPTY), ctx.fresh(Kind.MAYBE)
        # the unseen element against x: true or false on two values for a btree
        # comparison, else unknown
        if e.opno in self.catalog.btree_ops:
            values = Boolean.binary(ctx.fresh(Kind.TRUTH))
        else:
            values = Boolean.fresh(ctx)

        one = cast(Boolean, self.feval.call(e.opfuncid, [x.value, Opaque(element)], e))
        one = one.ite(x.null | element, values)
        return none.ite(empty, one).null_when(array.null)

    def _row_compare(self, e: RowCompareExpr) -> Boolean:
        """
        (a, b) < (c, d), as the executor's one step per pair (EEOP_ROWCOMPARE_STEP): the
        comparison support function of the family the tree names (opfamilies), for the
        pair operator's two types, not the operator, is called; a pair that isn't equal
        decides, an equal one hands over to the next pair. Past the last, all equal:
        true for <= and >=, false for < and > (EEOP_ROWCOMPARE_FINAL). Read from the
        last pair back. Each operator is a btree comparison (make_row_comparison_op)
        """
        ties = e.cmptype in (CompareType.COMPARE_LE, CompareType.COMPARE_GE)
        rest = Boolean.binary(self.ctx.true if ties else self.ctx.false)
        pairs = zip(
            e.opnos or (),
            e.opfamilies or (),
            e.inputcollids or (),
            e.largs or (),
            e.rargs or (),
            strict=True,
        )
        for opno, family, coll, left, right in reversed(list(pairs)):
            # a row comparison's operators are btree comparisons (make_row_comparison_op)
            c = self.catalog.btree_ops[opno]
            l, r = self.to_operand(left), self.to_operand(right)
            order = (c.opfamily, coll)
            equal = self.notebook.compare(order, CompareType.COMPARE_EQ, l.key, r.key)
            decides = self.notebook.compare(order, c.cmptype, l.key, r.key)
            # on two values the comparison support function answers, never NULL
            # (btree.sgml: "a null result is disallowed")
            on_values = Boolean(
                (equal & rest.t) | (~equal & decides),
                (equal & rest.f) | (~equal & ~decides),
            )
            # on a NULL side, by its strictness (lax_ops' takes a NULL as equal). The
            # operator's types are the same in every family that holds it
            support = self.catalog.supports[family, c.lefttype, c.righttype].oid
            nulls = cast(Boolean, self.feval.call(support, [l.value, r.value], e))
            rest = nulls.ite(l.null | r.null, on_values)

        return rest

    def _null_test(self, e: NullTest) -> Formula:
        """
        whether x IS NULL, or x IS NOT NULL, is true. A row's test (argisrow) reads
        its fields too: IS NULL when the row is NULL or all its fields are, IS NOT NULL
        when it isn't and none of its fields is. ROW(1, NULL) is neither
        (ExecEvalRowNullInt)
        """
        x, ctx = self.eval(e.arg), self.ctx
        is_null = e.nulltesttype is NullTestType.IS_NULL

        # the value's own NULL, whatever its type: x IS DISTINCT FROM NULL is a
        # NullTest on x (make_nulltest_from_distinct), and ROW(NULL, NULL)::pair IS NOT
        # DISTINCT FROM NULL is false
        if not e.argisrow:
            return x.null if is_null else ~x.null

        # a record from a call: whether its fields are all NULL, or none, is unknown
        if not isinstance(x, Record):
            fields = ctx.fresh(Kind.TRUTH)
            return x.null | fields if is_null else ~x.null & fields
        if is_null:
            return x.null | ctx.all(x.nulls)

        fields = ctx.all(~f for f in x.nulls)
        # ROW(...)::t's NULL constant at an attribute dropped from t (H.57): the planner
        # folds a ROW of constants into one row value, whose test skips the dropped
        # attribute; it splits any other ROW's test per argument, where that NULL makes
        # IS NOT NULL false (eval_const_expressions). A call or a $n may fold, and so
        # may a column: the planner first pulls up a subquery, a view or a WITH query,
        # and expands a virtual generated column, so `ROW(s.a, s.b)::t IS NOT NULL`
        # over FROM (SELECT 1 AS a, 2 AS b) s is true (subquery_planner, H.79)
        match e.arg:
            case RowExpr(args=tuple() as args) if len(args) > len(x.fields):
                if not all(isinstance(a, Const) for a in args):
                    fields &= ctx.fresh(Kind.TRUTH)
        return ~x.null & fields

    def _case(self, e: CaseExpr) -> Value:
        """
        CASE: the result of the first WHEN that is true, else the ELSE's (a NULL
        constant when none is written), a row field by field; each is of casetype
        already, PostgreSQL's cast written on it (transformCaseExpr). In CASE x WHEN v,
        x is evaluated once and each test is PostgreSQL's x = v, with the = the parser
        found (a user's too), x read there as a CaseTestExpr
        """
        tests = self
        if e.arg is not None:
            tests = Evaluator(self.env, self.subrow, self.to_operand(e.arg))
        whens = [(tests.pred(w.expr).t, self.eval(w.result)) for w in e.args or ()]
        # from the last WHEN back: its result where its test is true, else what
        # follows it
        result = self.eval(e.defresult)
        for test, then in reversed(whens):
            result = ite(test, then, result)
        return result

    def gives_rows(self, e: Expr | TableFunc):
        """does the expression return rows (set-returning fn)"""
        match e:
            # a strict function skips its call on a NULL argument: an empty set
            # (ExecMakeFunctionResultSet). The one place the call's arguments are read:
            # its value doesn't depend on them (FEval.retset_call). An operator runs its
            # function, opfuncid
            case (
                FuncExpr(funcretset=True, funcid=fn, args=args)
                | OpExpr(opretset=True, opfuncid=fn, args=args)
            ) if self.catalog.functions[fn].strict:
                return ~self.ctx.any(self.eval(a).null for a in args or ())
            case TableFunc(docexpr=doc) if doc is not None:
                return ~self.eval(doc).null
            case _:
                return self.ctx.true

    def project_set(self, calls: Sequence[Expr]) -> tuple[ProjectSet, Formula]:
        """
        the evaluation inside the ProjectSet nodes the planner builds for these
        set-returning calls, run as ROWS FROM's (rows_from), and the rows they let out: a
        node for each depth, one more than any call below (split_pathtarget_walker); a row
        while one call in each node has one, none for a strict call on a NULL argument
        (ExecProjectSRF, ExecMakeFunctionResultSet). SELECT generate_series(1, 2) AS a,
        unnest(NULL::int[]) AS b: b never has a row, so a has one on every row: a NN, b NULL
        """
        # with no call the planner adds no ProjectSet, and every row comes out
        # (grouping_planner): all() over nothing is true. The row stays the node's input:
        # what runs below the node (the Agg, the WindowAgg) reads all its rows, and only
        # the output drops them. The arguments are read inside the node: a nested call's
        # argument is its inner call's output
        ctx, env = self.ctx, self.env
        pairs = tuple((c, ctx.fresh(Kind.MATCH)) for c in calls)
        node = ProjectSet(env.analyzer, env.row, env.outer, pairs)
        inside = Evaluator(node)

        def depth(c: Expr) -> int:
            below = (
                d for d in calls if d is not c and any(n is d for n in walk(c, Query))
            )
            return 1 + max(map(depth, below), default=0)

        out = ctx.all(
            h.implies(inside.gives_rows(c))
            & ctx.any(g for d, g in pairs if depth(d) == depth(c))
            for c, h in pairs
        )
        return node, out

    def table_columns(self, tf: TableFunc) -> tuple[Value, ...]:
        ctx, never = self.ctx, {tf.ordinalitycol, *tf.notnulls}
        defaults = dict(enumerate(tf.coldefexprs or ()))
        columns = []
        for i, oid in enumerate(tf.coltypes or ()):
            null = ctx.false if i in never else ctx.fresh(Kind.MAYBE)
            if (default := defaults.get(i)) is not None:
                null &= self.eval(default).null
            columns.append(lift(null, self.catalog.shape(oid), ctx))
        return tuple(columns)

    def pred(self, e: Expr) -> Boolean:
        return cast(Boolean, self.eval(e))


_ROW_IN_FRAME = (
    FrameOption.START_OFFSET_FOLLOWING
    | FrameOption.END_OFFSET_PRECEDING
    | FrameOption.EXCLUDE_CURRENT_ROW
    | FrameOption.EXCLUDE_GROUP
)
