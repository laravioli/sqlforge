from __future__ import annotations

from collections.abc import Callable, Iterator
from dataclasses import dataclass
from typing import Literal, NamedTuple

from sqlforge.inference.context import Context, Formula, Kind
from sqlforge.tree.nodes import Expr

type Shape = Composite | Array | Literal["scalar", "unknown"]


@dataclass(frozen=True)
class Composite:
    fields: tuple[tuple[str, Shape], ...]
    attnums: tuple[int, ...]

    @staticmethod
    def positional(fields: tuple[tuple[str, Shape], ...]) -> Composite:
        return Composite(fields, tuple(range(1, len(fields) + 1)))


@dataclass(frozen=True, slots=True)
class Array:
    elem: Shape


@dataclass(frozen=True, slots=True)
class Datum:
    null: Formula
    shape: Shape
    fields: tuple[Datum, ...] = ()
    stored: bool = False

    @staticmethod
    def lift(null: Formula, shape: Shape, ctx: Context) -> Datum:
        match shape:
            case Composite():
                fields = tuple(
                    Datum.lift(ctx.fresh(Kind.MAYBE), s, ctx) for _, s in shape.fields
                )
            case _:
                fields = ()
        return Datum(null, shape, fields)

    def field(self, attnum: int) -> Datum:
        if not isinstance(self.shape, Composite):
            raise AssertionError()  # noqa: TRY004

        field = self.fields[self.shape.attnums.index(attnum)]
        return Datum(self.null | field.null, field.shape, field.fields, field.stored)

    @property
    def nulls(self) -> tuple[Formula, ...]:
        return tuple(self.null | f.null for f in self.fields)

    def ite(self, cond: Formula, r: Datum) -> Datum:
        """this column where cond holds, else r"""
        null = (cond & self.null) | (~cond & r.null)
        if self.shape != r.shape:
            return Datum(null, "unknown")
        fields = tuple(
            a.ite(cond, b) for a, b in zip(self.fields, r.fields, strict=True)
        )
        return Datum(null, self.shape, fields, self.stored and r.stored)

    def map(self, f: Callable[[Formula], Formula]) -> Datum:  # rename, copy, rebuild
        return Datum(
            f(self.null), self.shape, tuple(c.map(f) for c in self.fields), self.stored
        )

    def formulas(self) -> Iterator[Formula]:
        """every formula of the tree, in the order `map` visits them"""
        yield self.null
        for c in self.fields:
            yield from c.formulas()

    def pad(self, real: Formula) -> Datum:
        return Datum(real.implies(self.null), self.shape, self.fields, self.stored)


@dataclass(frozen=True, slots=True)
class Operand:
    """a side of a comparison"""

    datum: Datum
    key: Expr

    @property
    def null(self) -> Formula:
        return self.datum.null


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
