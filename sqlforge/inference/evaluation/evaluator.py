from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass, replace
from functools import reduce

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Formula, Kind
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
from sqlforge.inference.structures.types import Composite
from sqlforge.tree.enums import BoolTestType, NullTestType, ParamKind, SubLinkType
from sqlforge.tree.nodes import *

from .env import Env
from .notebook import ALL_NULL, ALL_SET, DOTTED_FIELD, PRED, Notebook
from .syntax import (
    BOOL_OID,
    DATETIME,
    UNKNOWN_OID,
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

    def eval(self, e: Node) -> Value:
        ctx = self.ctx

        match e:
            case Var(varno=n, varattno=0, varlevelsup=up):
                return Val.load(self.env.item(n, up), e)

            case Var(varno=n, varattno=attno, varlevelsup=up):
                item = Val.load(self.env.item(n, up), e)
                if attno < 0:  # system
                    return Scalar(item.null, "scalar", e)
                return item.field(item.type.index(attno), e)

            # (base).f, one step at a time: (base).a.b is ((base).a).b
            case FieldSelect(arg=arg, fieldnum=fieldnum):
                match self.eval(arg):
                    case CompositeV() as v:
                        return v.field(v.type.index(fieldnum), e)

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

            case RowExpr(args=args, row_typeid=oid):
                # ROW(...)::t holds a NULL constant for each attribute dropped from t,
                # which is no field (IS NOT NULL doesn't read it)
                match self.catalog.abstract_type(oid):
                    case Composite(attnums=tuple() as attnums) if len(args or ()) > len(
                        attnums
                    ):
                        args = tuple((args or ())[a - 1] for a in attnums)
                return Tuple(ctx.false, e, args or (), self.eval)

            # the statement's own parameter, $n
            case Param(paramkind=ParamKind.PARAM_EXTERN, paramid=n):
                return Unknown(ctx.param(n), e)

            # a constant of its type (consttype), NULL too: a string PostgreSQL left
            # untyped has its type decided by its use; a row's fields are its type's, each
            # maybe NULL ('(,)'::pair IS NULL is true), a NULL's too: PostgreSQL types a
            # set operation's NULL side with the other side's row type, and in SELECT NULL
            # UNION ALL SELECT ROW(NULL, NULL)::pair the row side IS NULL as well
            case Const(consttype=oid, constisnull=isnull):
                type = (
                    "untyped" if oid == UNKNOWN_OID else self.catalog.abstract_type(oid)
                )
                return Val.fresh(type, ctx.true if isnull else ctx.false, e, ctx)

            case SubLink(subLinkType=SubLinkType.EXPR_SUBLINK, subselect=query):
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

            case CoalesceExpr(args=args) | MinMaxExpr(args=args):
                options = [self.eval(x) for x in args or ()]
                null = ctx.all(v.null for v in options)
                # rewritten tree: the type is the node's (coalescetype, minmaxtype)
                # COALESCE: the first argument that isn't NULL
                # if isinstance(e, CoalesceExpr):
                #     return pick(
                #         "unknown", null, [(~v.null, v) for v in options], e, ctx
                #     )
                # GREATEST, LEAST: which argument wins depends on the values
                return Unknown(null, e)

            case NullIfExpr(args=(left, right)):
                l, r = self.eval(left), self.eval(right)
                null = l.null | self._compare_values("=", l, r).t
                if isinstance(l, CompositeV):  # l itself, or NULL
                    return CompositeV(null, l.type, e, l.stored, l.fields)
                # rewritten tree: a NullIfExpr, its type (opresulttype)
                return Unknown(null, e)
            case CaseExpr():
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

            # a cast that runs no function keeps NULL as it is: to a binary compatible
            # type (varchar to text), to a domain (its CHECK fails, never NULLs), a child
            # table's row to its parent's
            case (
                RelabelType(arg=this)
                | CoerceToDomain(arg=this)
                | ConvertRowtypeExpr(arg=this)
            ):
                return self.eval(this).cast("unknown", e, ctx)

            # rewritten tree: the cast's node gives its type (FuncExpr.funcresulttype,
            # CoerceViaIO, ArrayCoerceExpr: resulttype) and its function (funcid): only a
            # cast to time or timetz gives NULL from a value, an infinite timestamp
            # (NULL_FROM_INFINITY). Until then, any cast that runs a function may (a
            # FuncExpr cast is a call, below)
            case CoerceViaIO(arg=this) | ArrayCoerceExpr(arg=this):
                cast = self.eval(this).cast("unknown", e, ctx)
                return replace(cast, null=cast.null | ctx.fresh(Kind.MAYBE))

            case CollateExpr(arg=this):
                return self.eval(this)

            case ArrayExpr() | SubLink(subLinkType=SubLinkType.ARRAY_SUBLINK):
                return Scalar(ctx.false, "scalar", e)

            case SQLValueFunction(op=op) if op in DATETIME:
                return Scalar(ctx.false, "scalar", e)

            # this block should stay here
            # rewritten tree: the call's routine (FuncExpr.funcid, Aggref.aggfnoid):
            # count(...) and now() are never NULL (NEVER_NULL_CALLS)
            case FuncExpr() | Aggref() | WindowFunc():
                return Unknown(self._func(e), e)

            case _:
                return Unknown(ctx.fresh(Kind.MAYBE), e)

    def pred(self, e: Node) -> Pred:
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
            # (make_nulltest_from_distinct)
            case DistinctExpr(args=(l, r)):
                return Pred.binary(~self._not_distinct(l, r))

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

    def _not_distinct(self, left: Node, right: Node) -> Formula:
        # IS [NOT] DISTINCT FROM, the tree's DistinctExpr (under a NOT)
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
        left: Node,
        quantifier: Quantifier,
        inner: Node,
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

    def _branches(self, paths: Sequence[tuple[Formula, Pred]]) -> Pred:
        """the Pred of the branch that is taken; no branch taken is NULL"""
        # rewritten tree: the truth of the branch taken (CASE, COALESCE
        # in a predicate)
        return Pred(
            self.ctx.any(taken & p.t for taken, p in paths),
            self.ctx.any(taken & p.f for taken, p in paths),
        )

    def _case(self, expr: CaseExpr) -> Sequence[tuple[Formula, Node]]:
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

    def _coalesce(self, items: Sequence[Node]) -> Pred:
        """the first argument that isn't NULL decides"""
        # rewritten tree: COALESCE in a predicate: the first argument
        # that isn't NULL decides
        paths, null_so_far = [], self.ctx.true
        for item in items:
            p = self.pred(item)
            paths.append((null_so_far & ~p.as_null, p))
            null_so_far &= p.as_null
        return self._branches(paths)

    def _func(self, e: Node):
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
