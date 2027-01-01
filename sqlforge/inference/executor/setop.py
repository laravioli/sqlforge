from __future__ import annotations

from msgspec import Struct

from sqlforge.inference.executor.scan import SubqueryScan
from sqlforge.inference.structures.relation import Relation
from sqlforge.tree.enums import SetOperation
from sqlforge.tree.nodes import Expr

from .env import Env
from .evaluator import Evaluator


class SetOp(Struct, frozen=True):
    names: tuple[str, ...]
    op: SetOperation
    left: SetOp | SubqueryScan
    right: SetOp | SubqueryScan
    lcasts: tuple[Expr, ...]
    rcasts: tuple[Expr, ...]

    def __call__(self, env: Env) -> Relation:
        match self.op:
            case SetOperation.SETOP_UNION:
                return self.arm(self.left, self.lcasts, env).union(
                    self.arm(self.right, self.rcasts, env)
                )
            case SetOperation.SETOP_INTERSECT:
                return self.arm(self.left, self.lcasts, env).inter(
                    self.arm(self.right, self.rcasts, env)
                )
            case SetOperation.SETOP_EXCEPT:
                return self.arm(self.left, self.lcasts, env)
            case _:
                raise AssertionError()

    def arm(
        self, arm: SetOp | SubqueryScan, casts: tuple[Expr, ...], env: Env
    ) -> Relation:
        """arm analyzed in two stages, rel then cast"""
        match arm:
            case SetOp():
                ev = Evaluator(env.bind(arm(env).unstored(0, arm.names)))
            case SubqueryScan():
                ev = Evaluator(env.bind(arm(env)))

        return Relation.from_cols(
            env.ctx, tuple(ev.eval(e) for e in casts), ev.env.row.invariant
        )
