from __future__ import annotations

from dataclasses import dataclass
from typing import NamedTuple

from sqlforge.inference.context import Context, Formula, Kind
from sqlforge.tree.nodes import Expr

from .datum import Datum
from .types import AbstractType


@dataclass(frozen=True, slots=True)
class Value:
    """what an expression gives: a datum, and the expression itself, by which the
    notebook keys its facts (`a = b` read twice is one fact)"""

    datum: Datum
    key: Expr

    @property
    def null(self) -> Formula:
        return self.datum.null

    @classmethod
    def opaque(cls, null: Formula, type: AbstractType, ctx: Context, e: Expr) -> Value:
        return cls(Datum.fresh(null, type, ctx), e)


class Pred(NamedTuple):
    """
    dual-rail encoding:
        True:   (1,0)
        False:  (0,1)
        Unknow: (0,0)
    """

    t: Formula
    f: Formula

    def __and__(self, b: Pred):
        return Pred(self.t & b.t, self.f | b.f)

    def __or__(self, b: Pred):
        return Pred(self.t | b.t, self.f & b.f)

    def __invert__(self):
        return Pred(self.f, self.t)

    @property
    def as_null(self):
        return ~self.t & ~self.f

    def when(self, cond: Formula):
        return Pred(cond & self.t, cond & self.f)

    @staticmethod
    def binary(true: Formula):
        return Pred(true, ~true)

    @staticmethod
    def known(holds: Formula, known: Formula) -> Pred:
        """the result is unknown if known is false else the result is bool(holds)"""
        return Pred(known & holds, known & ~holds)

    @staticmethod
    def fresh(ctx: Context) -> Pred:
        u, v = ctx.fresh(Kind.TRUTH), ctx.fresh(Kind.TRUTH)
        return Pred(u, ~u & v)
