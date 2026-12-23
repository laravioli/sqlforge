from __future__ import annotations

from collections.abc import Callable, Generator, Iterable
from dataclasses import dataclass
from typing import cast

from sqlforge.introspection.structures import (
    ArrayType,
    BaseType,
    CompositeKind,
    CompositeType,
    DomainType,
    Oid,
    Operator,
    PGType,
    PGTypeRegister,
    ViewType,
)
from sqlforge.tree.nodefuncs import BOOL_OID, expr_type
from sqlforge.tree.nodes import Expr

from .structures.relation import ViewStore
from .structures.value import ArrayShape, Composite, Shape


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


class Catalog:
    def __init__(self, pg_types: PGTypeRegister, operators: Iterable[Operator]):
        self.views = ViewStore()
        self._types = pg_types
        self._shapes: dict[Oid, Shape] = {}
        self.relations = dict(sources(pg_types, self.shape))
        self.btree: dict[Oid, Operator] = {
            op.opno: op for op in operators if op.family is not None
        }

    def shape_of(self, e: Expr) -> Shape:
        oid = expr_type(e)
        return "opaque" if oid is None else self.shape(oid)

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
