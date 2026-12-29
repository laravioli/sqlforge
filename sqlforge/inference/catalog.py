from __future__ import annotations

from collections.abc import Callable, Generator, Sequence
from dataclasses import dataclass
from typing import cast

from sqlforge.introspection.structures import (
    ArrayType,
    BaseType,
    CompositeKind,
    CompositeType,
    DomainType,
    Oid,
    PGData,
    PGType,
    PGTypeRegister,
    SubscriptableType,
    ViewType,
)
from sqlforge.tree.nodefuncs import BOOL_OID, RECORD_OID, expr_type
from sqlforge.tree.nodes import Expr, FuncExpr, OpExpr, RangeTblFunction

from .structures.relation import ViewStore
from .structures.value import ArrayShape, Composite, Shape


class Catalog:
    def __init__(self, data: PGData):
        self.views = ViewStore()
        self._types = data.types
        self._shapes: dict[Oid, Shape] = {}
        self.relations = dict(sources(data.types, self.shape))
        self.functions = data.functions
        self.aggregates = data.aggregates
        self.window_functions = data.window_functions
        self.supports = data.supports
        self.btree_ops = data.btree_ops

    def fetch_strict(self, oid: Oid) -> bool:
        typ = self._types[oid]
        if isinstance(typ, SubscriptableType):
            return typ.fetch_strict
        return False

    def shape_of(self, e: Expr) -> Shape:
        oid = expr_type(e)
        if oid is None:
            return "opaque"
        match e:
            case FuncExpr(funcid=fn) | OpExpr(opfuncid=fn) if oid == RECORD_OID and (
                out := self.functions[fn].out
            ):
                return Composite.positional(tuple(("", self.shape(t)) for t in out))
            case _:
                return self.shape(oid)

    def shape(self, key: Oid) -> Shape:
        s = self._shapes.get(key)
        if s is None:
            t = self._unwrap_domain(key)

            match t:
                case CompositeType():
                    s = Composite(
                        tuple((a.name, self.shape(a.attr_type)) for a in t.attributes),
                        tuple(a.position for a in t.attributes),
                    )
                case ArrayType():
                    s = ArrayShape(self.shape(t.elemtype))
                case BaseType(oid=oid) if oid == BOOL_OID:
                    s = "boolean"
                case _:
                    s = "opaque"

            self._shapes[key] = s
        return s

    def dropped(self, functions: Sequence[RangeTblFunction]) -> tuple[int, ...]:
        """
        the attributes dropped from the row types a FROM item's functions return,
        numbered in the item (get_rte_attribute_is_dropped)
        """
        dropped: list[int] = []
        start = 0
        for f in functions:
            shape = self.shape_of(cast(Expr, f.funcexpr))
            if isinstance(shape, Composite):
                dropped += (
                    start + n
                    for n in range(1, f.funccolcount + 1)
                    if n not in shape.attnums
                )
            start += f.funccolcount
        return tuple(dropped)

    def is_row_type(self, e: Expr) -> bool:
        oid = expr_type(e)
        if oid is None:
            return False
        return oid == RECORD_OID or isinstance(self._unwrap_domain(oid), CompositeType)

    def domain_not_null(self, oid: Oid) -> bool:
        """whether oid is a domain NOT NULL, its own or a domain's it is over"""
        t = self._types.get(oid)
        return isinstance(t, DomainType) and t.notnull

    def _unwrap_domain(self, oid: Oid) -> PGType | None:
        """
        Unwrap domains down to the real type; None if the OID isn't in the register.
        """
        t = self._types.get(oid)
        while isinstance(t, DomainType):
            t = self._types.get(t.basetype)
        return t


@dataclass(frozen=True)
class Column:
    name: str
    oid: Oid
    shape: Shape
    nullable: bool


@dataclass(frozen=True)
class Table:
    oid: Oid
    shape: Composite
    columns: dict[str, Column]


@dataclass(frozen=True)
class View:
    oid: Oid
    shape: Composite
    columns: dict[str, Column]


def sources(
    register: PGTypeRegister, shp: Callable[[Oid], Shape]
) -> Generator[tuple[Oid, Table | View]]:
    for t in (_ for _ in register.values() if isinstance(_, CompositeType)):
        columns = {
            c.name: Column(c.name, c.attr_type, shp(c.attr_type), c.nullable)
            for c in t.attributes
        }
        # a composite type's own OID gives its row shape (Catalog.shape)
        row = cast(Composite, shp(t.oid))
        match t:
            case CompositeType(
                comp_kind=CompositeKind.TABLE
                | CompositeKind.PARTITIONED_TABLE
                | CompositeKind.FOREIGN_TABLE
                | CompositeKind.MATERIALIZED_VIEW
            ):
                yield t.relid, Table(t.oid, row, columns)

            case ViewType():
                yield t.relid, View(t.oid, row, columns)
