from __future__ import annotations

from collections.abc import Callable, Sequence
from dataclasses import dataclass, field
from functools import cached_property
from typing import Literal, NamedTuple

from sqlglot import exp

from sqlforge.inference.context import Context, Formula, Kind

from .col import Col
from .relation import Item
from .types import AbstractType, Array, Composite


@dataclass(frozen=True)
class _V:
    null: Formula
    type: AbstractType
    key: exp.Expr

    def col(self):
        return Col(self.null, self.type)

    def cast(self, type: AbstractType, key: exp.Expr):
        return _cast(self, type, self.null, key)


@dataclass(frozen=True)
class Scalar(_V):
    type: Literal["scalar", "untyped"] | Array


@dataclass(frozen=True)
class CompositeV(_V):
    type: Composite
    fields: tuple[Formula, ...]

    @staticmethod
    def build(item: Item, key: exp.Expr):
        return CompositeV(item.null, item.type, key, item.nulls)


@dataclass(frozen=True)
class Tuple(_V):
    type: Literal["unknown"] = field(default="unknown", init=False)
    args: Sequence[exp.Expr]
    _null_of: Callable[[exp.Expr], Formula]

    @cached_property
    def fields(self) -> tuple[Formula, ...]:
        return tuple(self._null_of(k) for k in self.args)


@dataclass(frozen=True)
class Unknown(_V):
    """a composite whose fields are unknown: column, function, Dot, CASE... or an unknown value"""

    type: Literal["unknown"] = field(default="unknown", init=False)


def _cast(from_: _V, type: AbstractType, null: Formula, key: exp.Expr) -> Value:
    match type:
        case "scalar" | "untyped" | Array():
            return Scalar(null, type, key)

        case Composite():
            if from_.type == type:
                assert isinstance(from_, CompositeV)
                return from_
            else:
                return CompositeV(
                    null, type, key, (null.bdd.true,) * len(type)
                )  # row cast

        case "unknown":
            return Unknown(null, key)


def to_value(
    type: AbstractType, null: Formula, key: exp.Expr
) -> Scalar | CompositeV | Unknown:
    match type:
        case "scalar" | "untyped" | Array():
            return Scalar(null, type, key)
        case Composite():
            return CompositeV(null, type, key, (null.bdd.true,) * len(type))
        case "unknown":
            return Unknown(null, key)


type Value = Scalar | CompositeV | Tuple | Unknown

type NullFormula = Formula
type PredicateFormula = tuple[Formula, Formula]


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
