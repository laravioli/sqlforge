from __future__ import annotations

from collections.abc import Callable, Mapping, Sequence
from dataclasses import dataclass, replace
from typing import Literal

from sqlforge.inference.structures import Oid

from .context import Context, Formula, Kind
from .lattice import Nullability
from .structures import ColumnResult

type Alias = str
type Column = str
type ColKey = tuple[Alias, Column]  # alias.column


@dataclass(frozen=True, slots=True)
class Composite:
    fields: tuple[tuple[str, AbstractType], ...]
    stored: Oid | None = None

    def abstract_type(self, field: str) -> AbstractType:
        for i, (n, _) in enumerate(self.fields):
            if n == field:
                return self.fields[i][1]
        assert False


@dataclass(frozen=True, slots=True)
class Array:
    elem: AbstractType


type AbstractType = Composite | Array | Literal["scalar", "untyped", "unknown"]


@dataclass(frozen=True, slots=True)
class Col:
    null: Formula
    type: AbstractType

    def map(self, f: Callable[[Formula], Formula]) -> Col:  # rename, copy, pad
        """transform null formula"""
        return replace(self, null=f(self.null))

    @property
    def stored(self) -> Oid | None:
        """the table whose rows the values are (for an array: its elements), if any"""
        match self.type:
            case Composite(stored=table) | Array(elem=Composite(stored=table)):
                return table
        return None

    @property
    def unstored(self) -> AbstractType:
        return _unstored(self.type)


def _unstored(type: AbstractType) -> AbstractType:
    match type:
        case Composite(fields=fields):
            return Composite(tuple((name, _unstored(s)) for name, s in fields))
        case Array(elem=elem):
            return Array(_unstored(elem))
    return type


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
        [*nulls, invariant]
        """
        return (*self.nulls, self.invariant)  # dont forget card when u add feature

    @property
    def support(self):
        return support(self.formulas)

    def result(self) -> tuple[ColumnResult, ...]:
        sat, inv = self.ctx.sat, self.invariant
        return tuple(
            ColumnResult(Nullability(sat(inv & c.null), sat(inv & ~c.null)), c.stored)
            for c in self.columns
        )

    def compress(self):
        hidden = {
            v
            for v in (self.invariant.support - support(self.nulls))
            if not self.ctx.is_global(v)
        }
        return (
            replace(self, invariant=self.ctx.bdd.exist(hidden, self.invariant))
            if hidden
            else self
        )

    def row(self, alias: str, stored: Oid | None = None):
        columns = self.columns
        names = self.names
        return Row(
            {
                alias: Item(
                    names,
                    columns,
                    self.ctx.false,
                    stored,
                    {name: names.index(name) for name in names},
                )
            },
            self.invariant,
        )

    def union(self, right: Relation) -> Relation:
        ctx = self.ctx
        side = ctx.fresh(Kind.UNION)
        return Relation(
            ctx,
            names=self.names,
            columns=tuple(
                Col(
                    (side & l.null) | (~side & r.null),
                    l.type if l.type == r.type else l.unstored,
                )
                for l, r in zip(self.columns, right.columns, strict=True)
            ),
            invariant=(side.implies(self.invariant) & (~side).implies(right.invariant)),
        )

    def inter(self, right: Relation) -> Relation:
        ctx = self.ctx
        return Relation(
            ctx=ctx,
            names=self.names,
            columns=self.columns,
            invariant=self.invariant
            & right.invariant
            & ctx.all(l.equiv(r) for l, r in zip(self.nulls, right.nulls, strict=True)),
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
    stored: Oid | None
    _index: dict[str, int]

    @property
    def null(self) -> Formula:
        return self.padded

    @property
    def nulls(self):
        return tuple(c.null for c in self.columns)

    @property
    def type(self) -> Composite:
        return Composite(
            tuple(zip(self.names, (c.type for c in self.columns))), self.stored
        )

    def col(self, column: Column):
        return self.columns[self._index[column]]

    def pad(self, real: Formula) -> Item:
        return replace(
            self,
            columns=tuple(col.map(real.implies) for col in self.columns),
            padded=real.implies(self.padded),
        )


@dataclass(frozen=True, slots=True)
class Subquery:
    """A variant of relation for subquery in an expression"""

    relation: Relation
    empty: Formula  # subquery returns no row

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

    def materialize(self):
        rel = self._relation
        ctx = rel.ctx

        fresh = {
            v: ctx.fresh(ctx.kind(v))
            for v in sorted(rel.support, key=ctx.bdd.level_of_var)
            if not ctx.is_global(v)
        }

        if not fresh:
            return rel

        let = lambda f: ctx.bdd.let(fresh, f)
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
        fs = src.copy(view.formulas, dest)

        return StoredView(
            columns=tuple(
                col.map(lambda _, i=i: fs[i]) for i, col in enumerate(view.columns)
            ),
            invariant=fs[-1],
        )

    def export(self, src: Context, key: Oid, rel: Relation):
        """
        current analysis -> viewstore
        """
        self.results[key] = rel.result()
        rel = rel.compress()
        dest = self._ctx
        order = sorted(rel.support, key=src.bdd.level_of_var)
        rename = {v: f"_{Context.kind(v).value}{i}" for i, v in enumerate(order)}
        src.declare(rename.values())
        dest.declare(rename.values())
        fs = [src.bdd.let(rename, f) for f in rel.formulas] if rename else rel.formulas
        fs = src.copy(fs, dest)

        self._store[key] = StoredView(
            columns=tuple(
                col.map(lambda _, i=i: fs[i]) for i, col in enumerate(rel.columns)
            ),
            invariant=fs[-1],
        )


@dataclass
class StoredView:
    columns: tuple[Col, ...]
    invariant: Formula

    @property
    def nulls(self):
        return tuple(c.null for c in self.columns)

    @property
    def formulas(self):
        """
        [*nulls, invariant]
        """
        return [*self.nulls, self.invariant]  # dont forget card when u add feature

    @property
    def support(self):
        return support(self.formulas)


def support(fs: Sequence[Formula]):
    return set().union(*(f.support for f in fs))
