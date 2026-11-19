from __future__ import annotations

from enum import StrEnum

from sqlglot import exp

from .context import Context, Formula, Kind
from .exception import Unsupported
from .structures.relation import Relation, Row


def setop(node: exp.SetOperation, left: Relation, right: Relation) -> Relation:
    match node:
        case exp.Union():
            return left.union(right)
        case exp.Intersect():
            return left.inter(right)
        case exp.Except():
            return left.except_(right)
        case _:
            raise AssertionError()


class JoinKind(StrEnum):
    COMMA = "COMMA"
    CROSS = "CROSS"
    INNER = "INNER"
    LEFT = "LEFT"
    RIGHT = "RIGHT"
    FULL = "FULL"

    @staticmethod
    def from_expr(join: exp.Join) -> JoinKind:
        side, kind, on = join.side, join.kind, join.args.get("on")
        if side in ("LEFT", "RIGHT", "FULL") and kind in ("", "OUTER"):
            return JoinKind(side)
        if not side and kind == "CROSS":
            return JoinKind.CROSS
        if not side and kind in ("", "INNER"):
            if on is not None:
                return JoinKind.INNER
            return JoinKind.COMMA if not kind else JoinKind.CROSS
        raise Unsupported(f"{side} {kind} JOIN")  # SEMI, ANTI, … are not Postgres


def join(ctx: Context, expr: exp.Join, left: Row, right: Row, on: Formula) -> Row:
    kind = JoinKind.from_expr(expr)
    ml = ctx.fresh(Kind.MATCH) if kind in (JoinKind.RIGHT, JoinKind.FULL) else ctx.true
    mr = ctx.fresh(Kind.MATCH) if kind in (JoinKind.LEFT, JoinKind.FULL) else ctx.true
    return left.pad(ml).cross(right.pad(mr)).filter((ml | mr) & (ml & mr).implies(on))
