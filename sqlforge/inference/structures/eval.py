from __future__ import annotations

from collections.abc import Callable, Sequence
from dataclasses import dataclass, field
from functools import cached_property
from typing import Literal, NamedTuple, overload

from pglast import ast

from sqlforge.inference.context import Context, Formula, Kind

from .col import CCol, Col, SCol
from .types import AbstractType, Array, Composite


@dataclass(frozen=True)
class Val:
    null: Formula
    type: AbstractType
    key: ast.Node

    def to_col(self) -> Col:
        raise NotImplementedError()

    def cast(self, type: AbstractType, key: ast.Node, ctx: Context) -> Value:
        # rewritten tree: a value read as a type; the tree gives the
        # type's OID, the catalog its shape
        match type:
            case "scalar" | "untyped" | Array():
                return Scalar(self.null, type, key)

            case Composite():
                match self:
                    case CompositeV() if self.type == type:
                        return self
                    case Tuple():
                        return self.as_composite(type, key, ctx)
                    case _:
                        return CompositeV.fresh(type, self.null, key, ctx)

            case "unknown":
                return Unknown(self.null, key)

    @staticmethod
    def fresh(
        type: AbstractType, null: Formula, key: ast.Node, ctx: Context
    ) -> Scalar | CompositeV | Unknown:
        match type:
            case "scalar" | "untyped" | Array():
                return Scalar(null, type, key)
            case Composite():
                col = CCol.fresh(null, type, ctx)
                return CompositeV(null, type, key, col.stored, col.fields)
            case "unknown":
                return Unknown(null, key)

    @staticmethod
    @overload
    def load(col: CCol, key: ast.Node) -> CompositeV: ...
    @staticmethod
    @overload
    def load(col: Col, key: ast.Node) -> Value: ...
    @staticmethod
    def load(col: Col, key: ast.Node) -> Value:
        match col:
            case CCol():
                return CompositeV(col.null, col.type, key, col.stored, col.fields)
            case SCol(type="unknown"):
                return Unknown(col.null, key)
            case SCol():
                return Scalar(col.null, col.type, key)  # type: ignore[arg-type]


type Value = Scalar | CompositeV | Tuple | Unknown


@dataclass(frozen=True)
class Scalar(Val):
    type: Array | Literal["scalar", "untyped"]
    inner_set: bool = False

    def to_col(self) -> Col:
        return SCol(self.null, self.type, self.inner_set)


@dataclass(frozen=True)
class CompositeV(Val):
    type: Composite
    stored: bool
    fields: tuple[Col, ...]

    @cached_property
    def nulls(self) -> tuple[Formula, ...]:
        return tuple(self.null | c.null for c in self.fields)

    def field(self, i: int, key: ast.Node) -> Value:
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

    @classmethod
    def pick(
        cls,
        type: Composite,
        null: Formula,
        arms: Sequence[tuple[Formula, Value]],
        key: ast.Node,
        ctx: Context,
    ) -> Value:
        """the value of the first arm whose condition holds (the last arm when none does):
        a composite keeps its fields, arm by arm, as UNION merges its sides"""
        # rewritten tree: the value of the arm taken (CASE, COALESCE), a
        # composite field by field
        (_, last), *rest = reversed(arms)
        col = last.to_col().as_type(type, ctx)
        for cond, v in rest:
            col = v.to_col().as_type(type, ctx).ite(cond, col)
        assert isinstance(col, CCol)
        return cls(null, type, key, col.stored, col.fields)


@dataclass(frozen=True)
class Tuple(Val):
    """a ROW(...)"""

    type: Literal["unknown"] = field(default="unknown", init=False)
    args: Sequence[ast.Node]
    _eval: Callable[[ast.Node], Value]

    @cached_property
    def values(self) -> tuple[Value, ...]:
        return tuple(self._eval(k) for k in self.args)

    @cached_property
    def nulls(self) -> tuple[Formula, ...]:
        return tuple(v.null for v in self.values)

    def to_col(self) -> Col:
        """an uncast ROW(...) is a record: no field can be selected later, so none is kept"""
        return SCol(self.null, "unknown")

    def as_composite(
        self,
        type: Composite,
        key: ast.Node,
        ctx: Context,
    ):
        # rewritten tree: ROW(...) of a named type (RowExpr.row_typeid)
        # keeps each field's value
        cols: list[Col] = []
        for v, (_, ft) in zip(self.values, type.fields):
            match ft:
                case Composite():
                    cols.append(v.cast(ft, v.key, ctx).to_col())
                case _:
                    cols.append(SCol(v.null, ft))
        return CompositeV(ctx.false, type, key, False, tuple(cols))


@dataclass(frozen=True)
class Unknown(Val):
    """a composite whose fields are unknown: column, function, Dot, CASE... or an unknown value"""

    type: Literal["unknown"] = field(default="unknown", init=False)

    def to_col(self) -> Col:
        return SCol(self.null, "unknown")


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
