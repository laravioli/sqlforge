from __future__ import annotations

from collections.abc import Callable, Generator, Iterable
from dataclasses import dataclass
from typing import cast

from sqlforge.introspection.structures import (
    ArrayType,
    CompositeKind,
    CompositeType,
    DomainType,
    Oid,
    Operator,
    PGType,
    PGTypeRegister,
    PseudoType,
    ViewType,
)
from sqlforge.tree.nodefuncs import expr_type
from sqlforge.tree.nodes import Expr

from .structures.relation import ViewStore
from .structures.types import AbstractType, Array, Composite


@dataclass(frozen=True)
class Column:
    name: str
    oid: Oid
    type: AbstractType
    nullable: bool


@dataclass(frozen=True)
class Table:
    oid: Oid
    type: Composite
    columns: dict[str, Column]


@dataclass(frozen=True)
class View:
    oid: Oid
    type: Composite
    columns: dict[str, Column]


def sources(
    register: PGTypeRegister, at: Callable[[Oid], AbstractType]
) -> Generator[tuple[Oid, Table | View]]:
    for t in (_ for _ in register.values() if isinstance(_, CompositeType)):
        columns = {
            c.name: Column(c.name, c.attr_type, at(c.attr_type), c.nullable)
            for c in t.attributes
        }
        # a composite type's own OID gives its row shape (Catalog.abstract_type)
        row = cast(Composite, at(t.oid))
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
        self._abstract_types: dict[Oid, AbstractType] = {}
        self.relations = dict(sources(pg_types, self.abstract_type))
        self.btree: dict[Oid, Operator] = {
            op.opno: op for op in operators if op.family is not None
        }

    def type_of(self, e: Expr) -> AbstractType:
        oid = expr_type(e)
        return "unknown" if oid is None else self.abstract_type(oid)

    def abstract_type(self, key: Oid) -> AbstractType:
        s = self._abstract_types.get(key)
        if s is None:
            t = self._unwrap_domain(key)
            if t is None or isinstance(t, PseudoType):
                s = "unknown"
            elif isinstance(t, ArrayType):
                s = Array(self.abstract_type(t.elemtype))
            elif not isinstance(t, CompositeType):
                s = "scalar"
            else:
                s = Composite(
                    tuple(
                        (a.name, self.abstract_type(a.attr_type)) for a in t.attributes
                    ),
                    tuple(a.position for a in t.attributes),
                )
            self._abstract_types[key] = s
        return s

    def _unwrap_domain(self, oid: Oid) -> PGType | None:
        """
        Unwrap domains down to the real type; None if the OID isn't in the register.
        """
        t = self._types.get(oid)
        while isinstance(t, DomainType):
            t = self._types.get(t.basetype)
        return t
