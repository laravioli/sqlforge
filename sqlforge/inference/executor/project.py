from msgspec import Struct

from sqlforge.inference.eval import Env, Evaluator
from sqlforge.inference.structures.relation import Relation, Row
from sqlforge.tree.nodes import Expr, FuncExpr, OpExpr, TargetEntry

from . import Node
from .agg import Agg
from .join import From


class Result(Struct, frozen=True):
    child: Node
    targets: tuple[TargetEntry, ...]
    srfs: tuple[FuncExpr | OpExpr, ...]

    def __call__(self, env: Env) -> Relation:
        ctx = env.ctx
        env = env.bind(self.child(env))
        env, out = Evaluator(env).project_set(self.srfs)
        ev = Evaluator(env)
        columns = tuple(ev.eval(t.expr) for t in self.targets if not t.resjunk)

        return Relation(
            ctx=ctx,
            columns=columns,
            invariant=env.row.filter(out).invariant & ctx.all(env.scope.side),
        )


class Filter(Struct, frozen=True):
    child: Agg | From
    qual: Expr

    def __call__(self, env: Env) -> Row:
        env = env.bind(self.child(env))
        return env.row.filter(Evaluator(env).pred(self.qual).t)
