from __future__ import annotations

from collections.abc import Callable, Iterator
from dataclasses import dataclass
from typing import ClassVar, Literal

from sqlforge.inference.context import Context, Formula, Kind
from sqlforge.tree.nodes import Expr

type Shape = ArrayShape | Composite | Literal["boolean", "opaque"]


@dataclass(frozen=True)
class Composite:
    fields: tuple[tuple[str, Shape], ...]
    attnums: tuple[int, ...]

    @staticmethod
    def positional(fields: tuple[tuple[str, Shape], ...]) -> Composite:
        return Composite(fields, tuple(range(1, len(fields) + 1)))


@dataclass(frozen=True)
class ArrayShape:
    elem: Shape


type Value = Array | Boolean | Opaque | Record


@dataclass(frozen=True, slots=True)
class Opaque:
    shape: ClassVar[Literal["opaque"]] = "opaque"
    null: Formula

    def formulas(self) -> Iterator[Formula]:
        yield self.null

    def map(self, fn: Callable[[Formula], Formula]) -> Opaque:
        return Opaque(fn(self.null))

    def null_when(self, c: Formula) -> Opaque:
        return Opaque(c | self.null)

    def ite(self, c: Formula, r: Value):
        return Opaque((c & self.null) | (~c & r.null))


@dataclass(frozen=True, slots=True)
class Record:
    shape: Composite
    null: Formula
    fields: tuple[Value, ...]
    stored: bool = False

    @property
    def nulls(self) -> tuple[Formula, ...]:
        return tuple(self.null | f.null for f in self.fields)

    def field(self, attnum: int) -> Value:
        return self.fields[self.shape.attnums.index(attnum)].null_when(self.null)

    def formulas(self) -> Iterator[Formula]:
        yield self.null
        for c in self.fields:
            yield from c.formulas()

    def map(self, fn: Callable[[Formula], Formula]) -> Record:
        fields = tuple(x.map(fn) for x in self.fields)
        return Record(self.shape, fn(self.null), fields, self.stored)

    def null_when(self, c: Formula) -> Record:
        return Record(self.shape, c | self.null, self.fields, self.stored)

    def ite(self, c: Formula, r: Record):
        if self.shape == r.shape:
            pairs = zip(self.fields, r.fields, strict=True)
            # pyrefly: ignore[bad-argument-type]
            fields = tuple(x.ite(c, y) for x, y in pairs)
            return Record(
                self.shape,
                (c & self.null) | (~c & r.null),
                fields,
                self.stored and r.stored,
            )
        return Opaque((c & self.null) | (~c & r.null))


@dataclass(frozen=True, slots=True)
class Array:
    shape: ArrayShape
    null: Formula

    def formulas(self) -> Iterator[Formula]:
        yield self.null

    def map(self, fn: Callable[[Formula], Formula]) -> Array:
        return Array(self.shape, fn(self.null))

    def null_when(self, c: Formula) -> Array:
        return Array(self.shape, c | self.null)

    def ite(self, c: Formula, r: Array):
        return Array(self.shape, (c & self.null) | (~c & r.null))


@dataclass(frozen=True, slots=True)
class Boolean:
    """
    dual-rail encoding:
        True:   (1,0)
        False:  (0,1)
        Unknow: (0,0)
    """

    shape: ClassVar[Literal["boolean"]] = "boolean"
    t: Formula
    f: Formula

    def __and__(self, b: Boolean):
        return Boolean(self.t & b.t, self.f | b.f)

    def __or__(self, b: Boolean):
        return Boolean(self.t | b.t, self.f & b.f)

    def __invert__(self):
        return Boolean(self.f, self.t)

    @property
    def null(self):
        return ~self.t & ~self.f

    def formulas(self) -> Iterator[Formula]:
        yield self.t
        yield self.f

    def map(self, fn: Callable[[Formula], Formula]) -> Boolean:
        return Boolean(fn(self.t), fn(self.f))

    def null_when(self, c: Formula) -> Boolean:
        return Boolean(~c & self.t, ~c & self.f)

    def ite(self, c: Formula, r: Boolean):
        return Boolean((c & self.t) | (~c & r.t), (c & self.f) | (~c & r.f))

    @staticmethod
    def binary(true: Formula):
        return Boolean(true, ~true)

    @staticmethod
    def fresh(ctx: Context) -> Boolean:
        u, v = ctx.fresh(Kind.TRUTH), ctx.fresh(Kind.TRUTH)
        return Boolean(u, ~u & v)


def lift(null: Formula, shape: Shape, ctx: Context) -> Value:
    """from null"""
    match shape:
        case Composite():
            fields = tuple(lift(ctx.fresh(Kind.MAYBE), s, ctx) for _, s in shape.fields)
            return Record(shape, null, fields)
        case "boolean":
            return Boolean.binary(ctx.fresh(Kind.TRUTH)).null_when(null)
        case "opaque":
            return Opaque(null)
        case ArrayShape():
            return Array(shape, null)


def ite(c: Formula, l: Value, r: Value) -> Value:
    match l, r:
        case Record(), Record():
            return l.ite(c, r)
        case Boolean(), Boolean():
            return l.ite(c, r)
        case Array(), Array():
            return l.ite(c, r)
        case _:
            return Opaque((c & l.null) | (~c & r.null))


@dataclass(frozen=True, slots=True)
class Operand:
    """a side of a comparison"""

    value: Value
    key: Expr

    @property
    def null(self) -> Formula:
        return self.value.null
