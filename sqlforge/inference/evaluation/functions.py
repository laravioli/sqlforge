from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Context, Kind
from sqlforge.inference.structures.value import (
    Composite,
    Record,
    Value,
    lift,
)
from sqlforge.introspection.builtins import NullWhen, RowsNull
from sqlforge.introspection.structures import (
    AggNull,
    Aggregate,
    Oid,
    WindowNull,
)
from sqlforge.tree.enums import FrameOption
from sqlforge.tree.nodes import Expr, FuncExpr, RangeTblFunction, WindowFunc


@dataclass(frozen=True)
class FEval:
    ctx: Context
    catalog: Catalog

    def call(self, funcid: Oid, args: Sequence[Value], e: Expr) -> Value:
        ctx = self.ctx
        fn = self.catalog.functions[funcid]
        shape = self.catalog.shape_of(e)
        skipped = ctx.any(a.null for a in args) if fn.strict else ctx.false
        if isinstance(e, FuncExpr) and e.funcvariadic:
            skipped |= args[-1].null & ctx.fresh(Kind.MAYBE)
        match fn.return_null:
            case "never_null":
                called = ctx.false
            case NullWhen() as rule:
                picked = [args[i].null for i in rule.args]
                called = ctx.all(picked) if rule.all else ctx.any(picked)
            # no rule: maybe NULL (a set-returning function's rule is result_set's)
            case _:
                called = ctx.fresh(Kind.MAYBE)
        return lift(skipped | called, shape, ctx)

    def retset_call(self, funcid: Oid, e: Expr) -> Value:
        ctx = self.ctx
        shape = self.catalog.shape_of(e)
        match self.catalog.functions[funcid].return_null:
            case RowsNull(never=never) if never and isinstance(shape, Composite):
                return Record(
                    shape,
                    ctx.false,
                    tuple(
                        lift(ctx.false if i in never else ctx.fresh(Kind.MAYBE), s, ctx)
                        for i, (_, s) in enumerate(shape.fields)
                    ),
                )
            case RowsNull(never=never):
                return lift(ctx.false if never else ctx.fresh(Kind.MAYBE), shape, ctx)
            # no rule, a user's function: maybe NULL
            case _:
                return lift(ctx.fresh(Kind.MAYBE), shape, ctx)

    def split(self, f: RangeTblFunction, value: Value) -> tuple[Value, ...]:
        ctx = self.ctx
        match value:
            # a row type's live attributes: a dropped one has no column (Catalog.dropped
            # says where it was)
            case Record(shape=Composite(attnums=attnums)):
                return tuple(value.field(n) for n in attnums)
            # a record a call returns
            case _ if f.funccolnames:
                return tuple(
                    lift(value.null | ctx.fresh(Kind.MAYBE), self.catalog.shape(o), ctx)
                    for o in f.funccoltypes or ()
                )
            # any other value is the item's one column
            case _:
                return (value,)

    def aggregate_rule(self, a: Aggregate, nargs: int) -> AggNull | None:
        if a.return_null is not None:
            return a.return_null
        return self._from_transfn(a.transfn, a.initnull, a.finalfn, nargs)

    def window_rule(
        self, e: WindowFunc, frame: FrameOption
    ) -> AggNull | WindowNull | None:
        if not e.winagg:
            return self.catalog.window_functions[e.winfnoid].return_null
        nargs = len(e.args or ())
        a = self.catalog.aggregates[e.winfnoid]
        plain = self.aggregate_rule(a, nargs)
        if a.mtransfn is None or a.return_null is not None:
            return plain
        moving = self._from_transfn(a.mtransfn, a.minitnull, a.mfinalfn, nargs)
        if a.moving_forced:
            return moving
        if frame & FrameOption.START_UNBOUNDED_PRECEDING:
            return plain
        return plain if moving == plain else None

    def _from_transfn(
        self, transfn: Oid, initnull: bool, finalfn: Oid | None, nargs: int
    ) -> AggNull | None:
        f = self.catalog.functions[transfn]
        if finalfn is not None or not f.strict or f.return_null != "never_null":
            return None
        if initnull:
            return AggNull.on_no_values(*range(nargs))
        return AggNull.never()
