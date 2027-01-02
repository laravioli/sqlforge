from typing import Protocol

from msgspec import Struct

from sqlforge.inference.context import Kind
from sqlforge.inference.structures.relation import Relation, Row, Subquery
from sqlforge.inference.structures.value import Shape, lift

from .env import Env


class Node(Protocol):
    def __call__(self, env: Env) -> Row: ...


class Root(Protocol):
    def __call__(self, env: Env) -> Relation: ...


class SubPlan(Struct, frozen=True):
    root: Root

    def __call__(self, env: Env) -> Subquery:
        relation = env.scope.child(self.root, env)
        sub = Subquery(relation, env.ctx.fresh(Kind.EMPTY))
        env.scope.side.append((~sub.empty).implies(relation.invariant))
        return sub


class FallBack(Struct, frozen=True):
    shapes: tuple[Shape, ...]

    def __call__(self, env: Env) -> Relation:
        ctx = env.ctx
        return Relation(
            ctx,
            tuple(lift(ctx.fresh(Kind.MAYBE), s, ctx) for s in self.shapes),
            ctx.true,
        )
