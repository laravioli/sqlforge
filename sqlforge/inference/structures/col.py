from __future__ import annotations

from collections.abc import Callable, Iterator
from dataclasses import dataclass
from typing import Literal, overload

from sqlforge.inference.context import Context, Formula, Kind

from .types import AbstractType, Array, Composite, common_type


@dataclass(frozen=True, slots=True)
class SCol:
    """scalar column"""

    null: Formula
    type: Array | Literal["scalar", "untyped", "unknown"]
    inner_set: bool = False  # TODO: array feature

    def map(self, f: Callable[[Formula], Formula]) -> SCol:  # rename, copy, rebuild
        return SCol(f(self.null), self.type, self.inner_set)

    def formulas(self) -> Iterator[Formula]:
        yield self.null

    def pad(self, real: Formula) -> SCol:
        return SCol(real.implies(self.null), self.type, self.inner_set)


@dataclass(frozen=True, slots=True)
class CCol:
    """
    composite column:
    one column per field, whose formula says when the field is
    NULL given the composite isn't
    """

    null: Formula
    type: Composite
    stored: bool
    fields: tuple[Col, ...]

    def map(self, f: Callable[[Formula], Formula]) -> CCol:  # rename, copy, rebuild
        return CCol(
            f(self.null), self.type, self.stored, tuple(c.map(f) for c in self.fields)
        )

    def formulas(self) -> Iterator[Formula]:
        """every formula of the tree, in the order `map` visits them"""
        yield self.null
        for c in self.fields:
            yield from c.formulas()

    def pad(self, real: Formula) -> CCol:
        return CCol(real.implies(self.null), self.type, self.stored, self.fields)


type Col = SCol | CCol


@overload
def fresh_col(null: Formula, type: Composite, ctx: Context) -> CCol: ...
@overload
def fresh_col(
    null: Formula, type: Array | Literal["scalar", "untyped", "unknown"], ctx: Context
) -> SCol: ...
def fresh_col(
    null: Formula,
    type: AbstractType,
    ctx: Context,
) -> Col:
    match type:
        case Composite():
            return CCol(
                null,
                type,
                null == ctx.true,
                tuple(
                    fresh_col(ctx.fresh(Kind.MAYBE), ft, ctx) for _, ft in type.fields
                ),
            )
        case _:
            return SCol(null, type)


def merge(side: Formula, l: Col, r: Col) -> Col:
    """UNION of two matched columns: the left row when `side` holds, else the right row"""
    null = (side & l.null) | (~side & r.null)
    match l, r:
        case CCol(), CCol():
            fields = tuple(
                merge(side, a, b) for a, b in zip(l.fields, r.fields, strict=True)
            )
            return CCol(null, l.type, l.stored and r.stored, fields)
        case SCol(), SCol():
            return SCol(null, l.type, l.inner_set and r.inner_set)
    raise AssertionError()


def matched(l: Col, r: Col, ctx: Context) -> tuple[Col, Col]:
    """two columns a set operation matches, as values of their common type"""
    t = common_type((l.type, r.type))
    return as_type(l, t, ctx), as_type(r, t, ctx)


def as_type(col: Col, type: AbstractType, ctx: Context) -> Col:
    return col if col.type == type else fresh_col(col.null, type, ctx)
