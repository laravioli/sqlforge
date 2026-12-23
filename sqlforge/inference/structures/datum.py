from __future__ import annotations

from collections.abc import Callable, Iterator
from dataclasses import dataclass

from sqlforge.inference.context import Context, Formula, Kind

from .shape import Composite, Shape


@dataclass(frozen=True, slots=True)
class Datum:
    null: Formula
    shape: Shape
    fields: tuple[Datum, ...] = ()
    stored: bool = False

    @staticmethod
    def from_null(null: Formula, shape: Shape, ctx: Context) -> Datum:
        match shape:
            case Composite():
                fields = tuple(
                    Datum.from_null(ctx.fresh(Kind.MAYBE), s, ctx)
                    for _, s in shape.fields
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
