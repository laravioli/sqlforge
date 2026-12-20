from __future__ import annotations

from collections.abc import Callable, Iterator
from dataclasses import dataclass

from sqlforge.inference.context import Context, Formula, Kind

from .types import AbstractType, Composite


@dataclass(frozen=True, slots=True)
class Datum:
    null: Formula
    type: AbstractType
    fields: tuple[Datum, ...] = ()
    stored: bool = False

    @staticmethod
    def from_null(null: Formula, type: AbstractType, ctx: Context) -> Datum:
        """NULL when null holds; a composite's fields each a fresh MAYBE variable"""
        match type:
            case Composite():
                fields = tuple(
                    Datum.from_null(ctx.fresh(Kind.MAYBE), t, ctx)
                    for _, t in type.fields
                )
            case _:
                fields = ()
        return Datum(null, type, fields)

    def field(self, attnum: int, ctx: Context) -> Datum:
        match self.type:
            case Composite() as t:
                field = self.fields[t.attnums.index(attnum)]
                return Datum(
                    self.null | field.null, field.type, field.fields, field.stored
                )
            case "unknown":
                return Datum(self.null | ctx.fresh(Kind.MAYBE), "unknown")

        raise ValueError()

    @property
    def nulls(self) -> tuple[Formula, ...]:
        return tuple(self.null | f.null for f in self.fields)

    def ite(self, cond: Formula, r: Datum) -> Datum:
        """this column where cond holds, else r"""
        null = (cond & self.null) | (~cond & r.null)
        if self.type != r.type:
            return Datum(null, "unknown")
        fields = tuple(
            a.ite(cond, b) for a, b in zip(self.fields, r.fields, strict=True)
        )
        return Datum(null, self.type, fields, self.stored and r.stored)

    def map(self, f: Callable[[Formula], Formula]) -> Datum:  # rename, copy, rebuild
        return Datum(
            f(self.null), self.type, tuple(c.map(f) for c in self.fields), self.stored
        )

    def formulas(self) -> Iterator[Formula]:
        """every formula of the tree, in the order `map` visits them"""
        yield self.null
        for c in self.fields:
            yield from c.formulas()

    def pad(self, real: Formula) -> Datum:
        return Datum(real.implies(self.null), self.type, self.fields, self.stored)
