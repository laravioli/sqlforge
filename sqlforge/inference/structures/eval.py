from __future__ import annotations

from collections.abc import Callable, Sequence
from dataclasses import dataclass, field
from functools import cached_property
from typing import Literal, NamedTuple

from sqlglot import exp

from sqlforge.inference.context import Context, Formula, Kind

from .col import CCol, Col, SCol, as_type, fresh_col, merge
from .relation import Item
from .types import AbstractType, Array, Composite


@dataclass(frozen=True)
class _V:
    null: Formula
    type: AbstractType
    key: exp.Expr

    def to_col(self) -> Col:
        raise NotImplementedError()

    def cast(self, type: AbstractType, key: exp.Expr, ctx: Context) -> Value:
        match type:
            case "scalar" | "untyped" | Array():
                return Scalar(self.null, type, key)

            case Composite():
                match self:
                    case CompositeV() if self.type == type:
                        return self
                    case Tuple():
                        return CompositeV.from_row(self, type, key, ctx)
                    case _:
                        return CompositeV.fresh(type, self.null, key, ctx)

            case "unknown":
                return Unknown(self.null, key)


type Value = Scalar | CompositeV | Tuple | Unknown


@dataclass(frozen=True)
class Scalar(_V):
    type: Array | Literal["scalar", "untyped"]
    inner_set: bool = False

    def to_col(self) -> Col:
        return SCol(self.null, self.type, self.inner_set)


@dataclass(frozen=True)
class CompositeV(_V):
    type: Composite
    stored: bool
    fields: tuple[Col, ...]

    @cached_property
    def nulls(self) -> tuple[Formula, ...]:
        return tuple(self.null | c.null for c in self.fields)

    def field(self, i: int, key: exp.Expr) -> Value:
        """one DOT step"""
        field = self.fields[i]
        null = self.null | field.null
        match field:
            case CCol():
                return CompositeV(null, field.type, key, field.stored, field.fields)
            case SCol(type="unknown"):
                return Unknown(null, key)
            case SCol():
                return Scalar(null, field.type, key)  # type: ignore[arg-type]

    def to_col(self) -> CCol:
        return CCol(self.null, self.type, self.stored, self.fields)

    @staticmethod
    def from_item(item: Item, key: exp.Expr):
        return CompositeV(item.null, item.type, key, item.stored, item.columns)

    @staticmethod
    def from_row(
        row: Tuple,
        type: Composite,
        key: exp.Expr,
        ctx: Context,
    ):
        cols: list[Col] = []
        for v, (_, ft) in zip(row.values, type.fields):
            match ft:
                case Composite():
                    cols.append(v.cast(ft, v.key, ctx).to_col())
                case _:
                    cols.append(SCol(v.null, ft))
        return CompositeV(ctx.false, type, key, False, tuple(cols))

    @staticmethod
    def fresh(
        type: Composite, null: Formula, key: exp.Expr, ctx: Context
    ) -> CompositeV:
        col = fresh_col(null, type, ctx)
        return CompositeV(null, type, key, col.stored, col.fields)


@dataclass(frozen=True)
class Tuple(_V):
    """a ROW(...)"""

    type: Literal["unknown"] = field(default="unknown", init=False)
    args: Sequence[exp.Expr]
    _eval: Callable[[exp.Expr], Value]

    @cached_property
    def values(self) -> tuple[Value, ...]:
        return tuple(self._eval(k) for k in self.args)

    @cached_property
    def nulls(self) -> tuple[Formula, ...]:
        return tuple(v.null for v in self.values)

    def to_col(self) -> Col:
        """an uncast ROW(...) is a record: no field can be selected later, so none is kept"""
        return SCol(self.null, "unknown")


@dataclass(frozen=True)
class Unknown(_V):
    """a composite whose fields are unknown: column, function, Dot, CASE... or an unknown value"""

    type: Literal["unknown"] = field(default="unknown", init=False)

    def to_col(self) -> Col:
        return SCol(self.null, "unknown")


def load(col: Col, key: exp.Expr) -> Value:
    match col:
        case CCol():
            return CompositeV(col.null, col.type, key, col.stored, col.fields)
        case SCol(type="unknown"):
            return Unknown(col.null, key)
        case SCol():
            return Scalar(col.null, col.type, key)  # type: ignore[arg-type]


def to_value(
    type: AbstractType, null: Formula, key: exp.Expr, ctx: Context
) -> Scalar | CompositeV | Unknown:
    match type:
        case "scalar" | "untyped" | Array():
            return Scalar(null, type, key)
        case Composite():
            return CompositeV.fresh(type, null, key, ctx)
        case "unknown":
            return Unknown(null, key)


def pick(
    type: AbstractType,
    null: Formula,
    arms: Sequence[tuple[Formula, Value]],
    key: exp.Expr,
    ctx: Context,
) -> Value:
    """the value of the first arm whose condition holds (the last arm when none does):
    a composite keeps its fields, arm by arm, as UNION merges its sides"""
    if not isinstance(type, Composite):
        return to_value(type, null, key, ctx)
    (_, last), *rest = reversed(arms)
    col = as_type(last.to_col(), type, ctx)
    for cond, v in rest:
        col = merge(cond, as_type(v.to_col(), type, ctx), col)
    assert isinstance(col, CCol)
    return CompositeV(null, type, key, col.stored, col.fields)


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
