from msgspec import Struct

from sqlforge.inference.context import Kind
from sqlforge.inference.eval import Env, Evaluator
from sqlforge.inference.structures.relation import Relation, Row
from sqlforge.tree.nodes import Expr, FuncExpr, OpExpr

from . import Node


class Agg(Struct, frozen=True):
    child: Node

    def __call__(self, env: Env) -> Row: ...


class PlainAgg(Agg, frozen=True):
    def __call__(self, env: Env) -> Row:
        env = env.bind(self.child(env))
        return env.row.group(env.ctx.fresh(Kind.EMPTY))


class GroupAgg(Agg, frozen=True):
    rtindex: int
    names: tuple[str, ...]
    groupexprs: tuple[Expr, ...]
    srfs: tuple[FuncExpr | OpExpr, ...]

    def __call__(self, env: Env) -> Row:
        ctx = env.ctx
        env = env.bind(self.child(env))
        env, out = Evaluator(env).project_set(self.srfs)
        dropped = tuple(n for n, x in enumerate(self.groupexprs, 1) if x is None)
        ev = Evaluator(env)
        row = env.row.filter(out).cross(
            Relation.from_cols(
                ctx,
                tuple(ev.eval(x) for x in self.groupexprs if x is not None),
                ctx.true,
            ).unstored(self.rtindex, self.names, dropped)
        )

        return row.group(ctx.false)
