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
from sqlforge.introspection.builtins import NullWhen, SRFNull
from sqlforge.introspection.structures import (
    Oid,
)
from sqlforge.tree.nodes import Expr, FuncExpr, RangeTblFunction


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
            case _:
                called = ctx.fresh(Kind.MAYBE)
        return lift(skipped | called, shape, ctx)

    def retset_call(self, funcid: Oid, e: Expr) -> Value:
        ctx = self.ctx
        shape = self.catalog.shape_of(e)
        match self.catalog.functions[funcid].return_null:
            case SRFNull(never=never) if never and isinstance(shape, Composite):
                return Record(
                    shape,
                    ctx.false,
                    tuple(
                        lift(ctx.false if i in never else ctx.fresh(Kind.MAYBE), s, ctx)
                        for i, (_, s) in enumerate(shape.fields)
                    ),
                )
            case SRFNull(never=never):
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
