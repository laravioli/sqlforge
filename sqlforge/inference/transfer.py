from __future__ import annotations

from sqlforge.tree.enums import JoinType, SetOperation
from sqlforge.tree.nodes import JoinExpr, SetOperationStmt

from .context import Context, Formula, Kind
from .structures.relation import Relation, Row


def setop(node: SetOperationStmt, left: Relation, right: Relation) -> Relation:
    match node.op:
        case SetOperation.SETOP_UNION:
            return left.union(right)
        case SetOperation.SETOP_INTERSECT:
            return left.inter(right)
        case SetOperation.SETOP_EXCEPT:
            return left.except_(right)
        case _:
            raise AssertionError()


_PAD_LEFT = (JoinType.JOIN_RIGHT, JoinType.JOIN_FULL)
_PAD_RIGHT = (JoinType.JOIN_LEFT, JoinType.JOIN_FULL)


def join(ctx: Context, expr: JoinExpr, left: Row, right: Row, on: Formula) -> Row:
    ml = ctx.fresh(Kind.MATCH) if expr.jointype in _PAD_LEFT else ctx.true
    mr = ctx.fresh(Kind.MATCH) if expr.jointype in _PAD_RIGHT else ctx.true
    return left.pad(ml).cross(right.pad(mr)).filter((ml | mr) & (ml & mr).implies(on))
