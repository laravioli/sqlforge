from __future__ import annotations

from collections.abc import Iterable, Mapping
from dataclasses import dataclass
from functools import cached_property
from typing import TYPE_CHECKING

from sqlforge.inference.context import Context, Formula, Kind
from sqlforge.introspection.structures import Oid

from .result import ColumnResult, Nullability
from .value import Composite, Record, Shape, Value, ite, lift

if TYPE_CHECKING:
    from sqlforge.inference.catalog import Table, View

type RtIndex = int


@dataclass(frozen=True, slots=True)
class Relation:
    """Rte Abstract Representation"""

    ctx: Context
    columns: tuple[Value, ...]
    invariant: Formula

    @property
    def is_empty(self) -> bool:
        return not self.ctx.sat(self.invariant)

    @property
    def nulls(self):
        return tuple(c.null for c in self.columns)

    @property
    def formulas(self) -> tuple[Formula, ...]:
        """
        [*every column formula, nested ones included, invariant]
        """
        # NOTE: dont forget card when u add feature
        return (
            *[f for c in self.columns for f in c.formulas()],
            self.invariant,
        )

    @property
    def support(self):
        return support(self.formulas)

    def result(self) -> tuple[ColumnResult, ...]:
        sat, inv = self.ctx.sat, self.invariant
        return tuple(
            ColumnResult(Nullability(sat(inv & c.null), sat(inv & ~c.null)))
            for c in self.columns
        )

    def compress(self):
        hidden = {
            v
            for v in (
                self.invariant.support
                - support(f for c in self.columns for f in c.formulas())
            )
            if not self.ctx.is_global(v)
        }
        return (
            Relation(
                self.ctx,
                self.columns,
                self.ctx.bdd.exist(hidden, self.invariant),
            )
            if hidden
            else self
        )

    def stored(self, rtindex: int, st: Table | View) -> Row:
        """FROM item rtindex: one row of a table or a view"""
        return Row(
            {
                rtindex: Record(
                    st.shape,
                    self.ctx.false,
                    self.columns,
                    True,
                )
            },
            self.invariant,
        )

    def unstored(
        self, rtindex: RtIndex, names: tuple[str, ...], dropped: tuple[int, ...] = ()
    ) -> Row:
        """unstored FROM item rtindex"""
        live = tuple(n for n in range(1, len(names) + 1) if n not in dropped)
        return Row(
            {
                rtindex: Record(
                    Composite(
                        tuple(
                            (names[n - 1], c.shape) for n, c in zip(live, self.columns)
                        ),
                        live,
                    ),
                    self.ctx.false,
                    self.columns,
                    False,
                )
            },
            self.invariant,
        )

    def union(self, right: Relation) -> Relation:
        """UNION: a row of one side or the other"""
        ctx = self.ctx
        side = ctx.fresh(Kind.UNION)
        with ctx.reordering_off():
            columns = tuple(
                ite(side, l, r)
                for l, r in zip(self.columns, right.columns, strict=True)
            )
        return Relation(
            ctx,
            columns=columns,
            invariant=(side.implies(self.invariant) & (~side).implies(right.invariant)),
        )

    def inter(self, right: Relation) -> Relation:
        """INTERSECT: a row of both sides"""
        ctx = self.ctx
        return Relation(
            ctx=ctx,
            columns=self.columns,
            invariant=self.invariant
            & right.invariant
            & ctx.all(l.equiv(r) for l, r in zip(self.nulls, right.nulls, strict=True)),
        )

    @classmethod
    def from_cols(cls, ctx: Context, cols: tuple[Value, ...], invariant: Formula):
        return cls(ctx, cols, invariant)

    @classmethod
    def from_shapes(cls, ctx: Context, shapes: Iterable[Shape], invariant: Formula):
        return cls(
            ctx,
            tuple(lift(ctx.fresh(Kind.MAYBE), s, ctx) for s in shapes),
            invariant,
        )

    @classmethod
    def from_table(cls, ctx: Context, table: Table):
        return cls(
            ctx,
            tuple(
                lift(
                    ctx.fresh(Kind.BASE) if col.nullable else ctx.false,
                    col.shape,
                    ctx,
                )
                for col in table.columns.values()
            ),
            ctx.true,
        )

    @classmethod
    def from_stored_view(cls, ctx: Context, sv: StoredView):
        return Template(cls(ctx, sv.columns, sv.invariant)).materialize()

    @classmethod
    def from_view(cls, ctx: Context, view: View):
        return cls(
            ctx,
            tuple(
                lift(
                    ctx.fresh(Kind.BASE) if col.nullable else ctx.false,
                    col.shape,
                    ctx,
                )
                for col in view.columns.values()
            ),
            ctx.true,
        )


@dataclass(frozen=True, slots=True)
class Row:
    """The row being transformed inside one scope"""

    items: Mapping[RtIndex, Record]
    invariant: Formula

    @staticmethod
    def unit(ctx: Context):
        return Row(items={}, invariant=ctx.true)

    def cross(self, right: Row) -> Row:
        return Row({**self.items, **right.items}, self.invariant & right.invariant)

    def filter(self, qual: Formula) -> Row:
        return Row(self.items, self.invariant & qual)

    def pad(self, real: Formula) -> Row:
        return Row(
            {a: i.null_when(~real) for a, i in self.items.items()},
            real.implies(self.invariant),
        )

    def group(self, empty: Formula):
        return Group(self.items, empty | self.invariant, empty)


@dataclass(frozen=True, slots=True)
class Group(Row):
    """The row representing a group"""

    empty: Formula

    def filter(self, qual: Formula) -> Group:
        return Group(self.items, self.invariant & qual, self.empty)


@dataclass(frozen=True, slots=True)
class Subquery:
    """A variant of relation for subquery in an expression"""

    relation: Relation
    empty: Formula

    @property
    def nulls(self):
        return self.relation.nulls


@dataclass(frozen=True)
class Template:
    """Factory of cte/table relation"""

    _relation: Relation

    @cached_property
    def _support(self) -> list[str]:
        return sorted(self._relation.support, key=self._relation.ctx.bdd.level_of_var)

    def materialize(self):
        rel = self._relation
        ctx = rel.ctx
        fresh = {
            v: ctx.fresh(ctx.kind(v)) for v in self._support if not ctx.is_global(v)
        }

        if not fresh:
            return rel

        let = lambda f: ctx.substitute(fresh, f)
        return Relation(
            ctx, tuple(col.map(let) for col in rel.columns), let(rel.invariant)
        )


class ViewStore:
    def __init__(self):
        self._ctx = Context()
        self._store: dict[Oid, StoredView] = {}
        self.results: dict[Oid, tuple[ColumnResult, ...]] = {}

    def import_(self, dest: Context, key: Oid) -> StoredView | None:
        """
        viewstore -> currrent analysis
        """
        view = self._store.get(key)
        if view is None:
            return

        src = self._ctx
        dest.declare(sorted(view.support, key=src.bdd.level_of_var))
        fs = list(dict.fromkeys(view.formulas))
        cp = dict(zip(fs, src.copy(fs, dest)))
        return StoredView(
            columns=tuple(c.map(cp.__getitem__) for c in view.columns),
            invariant=cp[view.invariant],
        )

    def export(self, src: Context, key: Oid, rel: Relation):
        """
        current analysis -> viewstore
        """
        self.results[key] = rel.result()
        rel = rel.compress()
        dest = self._ctx
        order = sorted(rel.support, key=src.bdd.level_of_var)
        # canonical names, shared by all stored views (safe: every import_ is materialized to fresh variables)
        rename = {v: f"_{Context.kind(v).value}{i}" for i, v in enumerate(order)}
        src.declare(rename.values())
        dest.declare(rename.values())
        new = {v: src.var(n) for v, n in rename.items()}
        fs = list(dict.fromkeys(rel.formulas))
        cp = dict(zip(fs, src.copy([src.substitute(new, f) for f in fs], dest)))
        self._store[key] = StoredView(
            columns=tuple(c.map(cp.__getitem__) for c in rel.columns),
            invariant=cp[rel.invariant],
        )


@dataclass
class StoredView:
    columns: tuple[Value, ...]
    invariant: Formula

    @property
    def formulas(self) -> tuple[Formula, ...]:
        """
        [*every column formula, nested ones included, invariant]
        """
        # NOTE: dont forget card when u add feature
        return (
            *[f for c in self.columns for f in c.formulas()],
            self.invariant,
        )

    @property
    def support(self):
        return support(self.formulas)


def support(fs: Iterable[Formula]):
    return set().union(*(f.support for f in fs))
