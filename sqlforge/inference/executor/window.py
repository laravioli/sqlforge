from msgspec import Struct

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Kind
from sqlforge.inference.structures.relation import Row
from sqlforge.inference.structures.value import Value
from sqlforge.introspection.builtins import AggNull, NoRowWith, NoRowWithAll, WindowNull
from sqlforge.tree.enums import FrameOption
from sqlforge.tree.nodes import WindowFunc

from .env import Env
from .evaluator import Evaluator
from .node import Node


class WindowAgg(Struct, frozen=True):
    child: Node
    windows: tuple[WindowFunc, ...]
    frames: tuple[FrameOption, ...]

    def __call__(self, env: Env) -> Row:
        env = env.bind(self.child(env))
        ev = Evaluator(env)
        for w in self.windows:
            env.notebook.values[id(w)] = self._val(w, ev)
        return env.row

    def _val(self, e: WindowFunc, ev: Evaluator) -> Value:
        ctx, args = ev.ctx, list(e.args or ())
        frame = self.frames[e.winref - 1]
        holds = not frame & _ROW_IN_FRAME

        match _window_rule(e, frame, ev.catalog):
            # count over a frame, row_number: never NULL
            case "never_null" | WindowNull.NEVER:
                return ev.to_value(ctx.false, e)
            # an aggregate over a frame that holds the current row: as over a group
            case NoRowWith(args=nvs) if holds:
                return ev.to_value(ev.no_value(e, args, nvs), e)
            # every argument the call passes
            case NoRowWithAll() if holds:
                return ev.to_value(ev.no_value(e, args, range(len(args))), e)
            case WindowNull.FRAME_ROW if holds:
                return ev.to_value(ev.on_some_row(args[0]), e)
            case WindowNull.PARTITION_ROW:
                return ev.to_value(ev.on_some_row(args[0]), e)
            # n and d are read on the current row, x on another: d outside the partition
            case WindowNull.ROW_OR_DEFAULT:
                x, n, d = args
                elsewhere = ev.eval(d).null | ev.on_some_row(x)
                null = ev.eval(n).null | (elsewhere & ctx.fresh(Kind.MAYBE))
                return ev.to_value(null, e)
            # no rule (lag(x), nth_value, stddev, a user's), or a frame that may not
            # hold the current row: maybe NULL
            case _:
                return ev.to_value(ctx.fresh(Kind.MAYBE), e)


_ROW_IN_FRAME = (
    FrameOption.START_OFFSET_FOLLOWING
    | FrameOption.END_OFFSET_PRECEDING
    | FrameOption.EXCLUDE_CURRENT_ROW
    | FrameOption.EXCLUDE_GROUP
)


def _window_rule(
    e: WindowFunc, frame: FrameOption, catalog: Catalog
) -> WindowNull | AggNull | None:
    if not e.winagg:
        return catalog.window_functions[e.winfnoid].return_null
    fixed, moving = catalog.aggregates[e.winfnoid].win_rule
    # UNBOUNDED PRECEDING: the frame start never moves (initialize_peragg)
    return fixed if frame & FrameOption.START_UNBOUNDED_PRECEDING else moving
