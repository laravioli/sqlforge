from __future__ import annotations

from collections.abc import Iterable, Mapping
from dataclasses import dataclass, replace
from functools import cached_property

from sqlforge.inference.context import Context, Formula, Kind
from sqlforge.introspection.structures import Oid

from .col import Col, as_common_type, ite
from .result import ColumnResult, Nullability
from .types import Composite

type Alias = str
type Column = str
type ColKey = tuple[Alias, Column]  # alias.column


@dataclass(frozen=True, slots=True)
class Relation:
    """Result of a scope or a cte/table/view materialization"""

    ctx: Context
    names: tuple[str, ...]
    columns: tuple[Col, ...]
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
                self.names,
                self.columns,
                self.ctx.bdd.exist(hidden, self.invariant),
            )
            if hidden
            else self
        )

    def row(self, alias: str, stored: bool = False, type: Composite | None = None):
        columns = self.columns
        names = self.names
        return Row(
            {
                alias: Item(
                    names,
                    columns,
                    self.ctx.false,
                    stored,
                    type,
                    {name: names.index(name) for name in names},
                )
            },
            self.invariant,
        )

    def union(self, right: Relation) -> Relation:
        ctx = self.ctx
        side = ctx.fresh(Kind.UNION)
        with ctx.reordering_off():
            columns = tuple(
                ite(side, *as_common_type(l, r, ctx))
                for l, r in zip(self.columns, right.columns, strict=True)
            )
        return Relation(
            ctx,
            names=self.names,
            columns=columns,
            invariant=(side.implies(self.invariant) & (~side).implies(right.invariant)),
        )

    def inter(self, right: Relation) -> Relation:
        ctx = self.ctx
        return Relation(
            ctx=ctx,
            names=self.names,
            columns=tuple(
                as_common_type(l, r, ctx)[0]
                for l, r in zip(self.columns, right.columns, strict=True)
            ),
            invariant=self.invariant
            & right.invariant
            & ctx.all(l.equiv(r) for l, r in zip(self.nulls, right.nulls, strict=True)),
        )

    def except_(self, right: Relation) -> Relation:
        return replace(
            self,
            columns=tuple(
                as_common_type(l, r, self.ctx)[0]
                for l, r in zip(self.columns, right.columns, strict=True)
            ),
        )

    def subquery(self, empty: bool | None) -> Subquery:
        if empty is True:
            eps = self.ctx.true
        elif empty is False:
            eps = self.ctx.false
        else:
            eps = self.ctx.fresh(Kind.EMPTY)
        return Subquery(self, eps)


@dataclass(frozen=True, slots=True)
class Row:
    """The row being transformed inside one scope"""

    items: Mapping[Alias, Item]
    invariant: Formula

    @staticmethod
    def unit(ctx: Context):
        return Row(items={}, invariant=ctx.true)

    def cross(self, right: Row) -> Row:
        return Row({**self.items, **right.items}, self.invariant & right.invariant)

    def filter(self, on: Formula) -> Row:
        return Row(self.items, self.invariant & on)

    def pad(self, real: Formula) -> Row:
        return Row(
            {a: i.pad(real) for a, i in self.items.items()},
            real.implies(self.invariant),
        )


@dataclass(frozen=True, slots=True)
class Item:
    names: tuple[str, ...]
    columns: tuple[Col, ...]
    padded: Formula
    stored: bool
    _type: Composite | None
    _index: dict[str, int]

    @property
    def null(self) -> Formula:
        return self.padded

    @property
    def nulls(self):
        return tuple(c.null for c in self.columns)

    @property
    def type(self) -> Composite:
        if self._type is not None:
            return self._type
        return Composite(tuple(zip(self.names, (c.type for c in self.columns))))

    def col(self, column: Column):
        return self.columns[self._index[column]]

    def pad(self, real: Formula) -> Item:
        return replace(
            self,
            columns=tuple(col.pad(real) for col in self.columns),
            padded=real.implies(self.padded),
        )


@dataclass(frozen=True, slots=True)
class Subquery:
    """A variant of relation for subquery in an expression"""

    relation: Relation
    empty: Formula

    @property
    def scalar_null(self):
        # if is_single_row(e): NOTE: would be done with card analysis
        #     head = e.expressions[0].unalias()
        #     return ctx.false if isinstance(head, exp.Count) else ctx.fresh(Kind.MAYBE)
        return self.empty | self.relation.nulls[0]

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
        return replace(
            rel,
            columns=tuple(col.map(let) for col in rel.columns),
            invariant=let(rel.invariant),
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
    columns: tuple[Col, ...]
    invariant: Formula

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


def support(fs: Iterable[Formula]):
    return set().union(*(f.support for f in fs))
