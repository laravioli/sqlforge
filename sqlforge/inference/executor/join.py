from __future__ import annotations

from collections.abc import Sequence

from msgspec import Struct

from sqlforge.inference.context import Kind
from sqlforge.inference.structures.relation import Relation, Row
from sqlforge.tree.enums import JoinType
from sqlforge.tree.nodes import Expr

from .env import Env
from .evaluator import Evaluator
from .scan import Scan

_PAD_LEFT = (JoinType.JOIN_RIGHT, JoinType.JOIN_FULL)
_PAD_RIGHT = (JoinType.JOIN_LEFT, JoinType.JOIN_FULL)


class Join(Struct, frozen=True):
    rtindex: int
    names: tuple[str, ...]
    joinaliasvars: tuple[Expr | None, ...]
    jointype: JoinType
    left: Join | Scan
    right: Join | Scan
    qual: Expr | None

    def __call__(self, env: Env) -> Row:
        ctx = env.ctx
        lr = self.left(env)
        rr = self.right(env.extend(lr))
        on = (
            Evaluator(env.bind(lr.cross(rr))).pred(self.qual).t
            if self.qual is not None
            else ctx.true
        )
        ml = ctx.fresh(Kind.MATCH) if self.jointype in _PAD_LEFT else ctx.true
        mr = ctx.fresh(Kind.MATCH) if self.jointype in _PAD_RIGHT else ctx.true
        row = lr.pad(ml).cross(rr.pad(mr)).filter((ml | mr) & (ml & mr).implies(on))
        dropped = tuple(n for n, x in enumerate(self.joinaliasvars, 1) if x is None)
        ev = Evaluator(env.bind(row))

        return row.cross(
            Relation.from_cols(
                ctx,
                tuple(ev.eval(x) for x in self.joinaliasvars if x is not None),
                ctx.true,
            ).unstored(self.rtindex, self.names, dropped)
        )


class From(Struct, frozen=True):
    items: Sequence[Join | Scan]

    def __call__(self, env: Env):
        row = env.row
        for item in self.items:
            row = row.cross(item(env.extend(row)))
        return row
