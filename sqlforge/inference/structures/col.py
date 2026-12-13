from __future__ import annotations

from collections.abc import Callable, Iterator
from dataclasses import dataclass
from typing import Literal, Self, final, overload

from sqlforge.inference.context import Context, Formula, Kind

from .types import AbstractType, Array, Composite


@dataclass(frozen=True, slots=True)
class _Col:
    null: Formula
    type: AbstractType

    def map(self, f: Callable[[Formula], Formula]) -> Self: ...
    def formulas(self) -> Iterator[Formula]: ...
    def pad(self, real: Formula) -> Self: ...

    @staticmethod
    @overload
    def fresh(
        null: Formula,
        type: Array | Literal["scalar", "untyped", "unknown"],
        ctx: Context,
    ) -> SCol: ...
    @staticmethod
    @overload
    def fresh(null: Formula, type: Composite, ctx: Context) -> CCol: ...
    @staticmethod
    def fresh(
        null: Formula,
        type: AbstractType,
        ctx: Context,
    ) -> Col:
        # rewritten tree: a column of a type with fresh variables: a nullable
        # table column, an unknown composite's fields
        match type:
            case Composite():
                return CCol(
                    null,
                    type,
                    null == ctx.true,
                    tuple(
                        _Col.fresh(ctx.fresh(Kind.MAYBE), ft, ctx)
                        for _, ft in type.fields
                    ),
                )
            case _:
                return SCol(null, type)

    def as_type(self, type: AbstractType, ctx: Context) -> Self | Col:
        # rewritten tree: a column read as a type, a composite's fields kept
        # only when the types agree
        # it should become identity fn and be deleted with rewrite tree
        return self if self.type == type else _Col.fresh(self.null, type, ctx)

    def ite(self, cond: Formula, r: Col) -> Col:
        """“l where cond holds, else r"""
        null = (cond & self.null) | (~cond & r.null)
        match self, r:
            case CCol(), CCol():
                fields = tuple(
                    a.ite(cond, b) for a, b in zip(self.fields, r.fields, strict=True)
                )
                return CCol(null, self.type, self.stored and r.stored, fields)
            case SCol(), SCol():
                return SCol(null, self.type, self.inner_set and r.inner_set)
        raise AssertionError()


@final
@dataclass(frozen=True, slots=True)
class SCol(_Col):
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


@final
@dataclass(frozen=True, slots=True)
class CCol(_Col):
    """composite column"""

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
