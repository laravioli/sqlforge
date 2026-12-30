from __future__ import annotations

from sqlforge.tree.enums import SetOperation
from sqlforge.tree.nodes import SetOperationStmt

from .structures.relation import Relation


def setop(node: SetOperationStmt, left: Relation, right: Relation) -> Relation:
    match node.op:
        case SetOperation.SETOP_UNION:
            return left.union(right)
        case SetOperation.SETOP_INTERSECT:
            return left.inter(right)
        case SetOperation.SETOP_EXCEPT:
            return left
        case _:
            raise AssertionError()
