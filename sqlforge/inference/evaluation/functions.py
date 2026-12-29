from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass
from typing import cast

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Context, Kind
from sqlforge.inference.structures.value import (
    Composite,
    Opaque,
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
        skipped = ctx.any(a.null for a in args) if fn.strict else ctx.false
        match fn.return_null:
            case "never_null":
                called = ctx.false
            case NullWhen() as rule:
                picked = [args[i].null for i in rule.args]
                called = ctx.all(picked) if rule.all else ctx.any(picked)
            case RowsNull(never=never):
                called = ctx.false if never else ctx.fresh(Kind.MAYBE)
            case None:
                called = ctx.fresh(Kind.MAYBE)

        return lift(skipped | called, self.catalog.shape_of(e), ctx)

    # this is slop
    def split(self, f: RangeTblFunction, value: Value) -> tuple[Value, ...]:
        ctx, types = self.ctx, f.funccoltypes or ()
        if not self.catalog.is_row_type(cast(Expr, f.funcexpr)):
            return (value,)
        match value:
            case Record(shape=Composite(attnums=attnums)):
                return tuple(
                    value.field(n) if n in attnums else Opaque(ctx.true)
                    for n in range(1, len(types) + 1)
                )
            # a record a call returns: no layout known, each column maybe NULL, and
            # NULL where the row is. A column a set-returning built-in never gives NULL
            # is NULL only there (jsonb_each's key and value, the built-ins file)
            case _:
                match f.funcexpr:
                    case FuncExpr(funcretset=True, funcid=fn):
                        rule = self.catalog.functions[fn].return_null
                    # a call that gives one row: no rule about its columns
                    case _:
                        rule = None
                never = rule.never if isinstance(rule, RowsNull) else ()
                return tuple(
                    lift(
                        value.null
                        | (ctx.false if i in never else ctx.fresh(Kind.MAYBE)),
                        self.catalog.shape(o),
                        ctx,
                    )
                    for i, o in enumerate(types)
                )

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
