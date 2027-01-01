from msgspec import Struct

from sqlforge.inference.context import Formula, Kind
from sqlforge.inference.structures.relation import Relation, Row
from sqlforge.inference.structures.value import Value
from sqlforge.introspection.builtins import NoRowWith, NoRowWithAll
from sqlforge.tree.nodes import Aggref, Expr, FuncExpr, OpExpr

from .env import Env
from .evaluator import Evaluator
from .node import Node
from .notebook import Notebook


class Agg(Struct, frozen=True):
    child: Node
    aggregates: tuple[Aggref, ...]

    def __call__(self, env: Env) -> Row: ...

    def _compute(self, ev: Evaluator, empty: Formula) -> None:
        notebook = ev.notebook
        local_aggs: dict[Aggref, Value] = {}

        for a in self.aggregates:
            if a in local_aggs:
                val = local_aggs[a]
            elif self._is_reusable(a, notebook):
                val = local_aggs[a] = self._val(a, ev, empty)
            else:
                val = self._val(a, ev, empty)

            notebook.computed[id(a)] = val

    def _val(self, e: Aggref, ev: Evaluator, empty: Formula) -> Value:
        ctx = ev.env.ctx
        args = [t.expr for t in e.args or () if not t.resjunk]
        match ev.catalog.aggregates[e.aggfnoid].rule:
            case None:
                return ev.to_value(ctx.fresh(Kind.MAYBE), e)
            case "never_null":
                return ev.to_value(ctx.false, e)
            case NoRowWith(args=nvs):
                none = ev.no_value(e, args, nvs)
                return ev.to_value(empty | none, e)
            # every argument the call passes: the Aggref gives the count
            case NoRowWithAll():
                none = ev.no_value(e, args, range(len(args)))
                return ev.to_value(empty | none, e)

    def _is_reusable(self, e: Aggref, notebook: Notebook) -> bool:
        inputs = (
            *(t.expr for t in e.args or ()),
            *(e.aggdirectargs or ()),
            *((e.aggfilter,) if e.aggfilter is not None else ()),
        )
        return all(map(notebook.reusable, inputs))


class PlainAgg(Agg, frozen=True):
    def __call__(self, env: Env) -> Row:
        env = env.bind(self.child(env))
        no_row = env.ctx.fresh(Kind.EMPTY)
        self._compute(Evaluator(env), no_row)  # side-effect
        return env.row.void_when(no_row)


class GroupAgg(Agg, frozen=True):
    rtindex: int
    names: tuple[str, ...]
    groupexprs: tuple[Expr, ...]
    srfs: tuple[FuncExpr | OpExpr, ...]

    def __call__(self, env: Env) -> Row:
        ctx = env.ctx
        env = env.bind(self.child(env))
        env, out = Evaluator(env).project_set(self.srfs)
        ev = Evaluator(env)
        self._compute(ev, ctx.false)  # side-effect
        return env.row.filter(out).cross(
            Relation.from_cols(
                ctx,
                tuple(ev.eval(x) for x in self.groupexprs),
                ctx.true,
            ).unstored(self.rtindex, self.names)
        )
