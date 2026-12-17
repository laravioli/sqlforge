from __future__ import annotations

from collections.abc import Generator
from dataclasses import dataclass

from sqlforge.introspection.structures import (
    ArrayType,
    CompositeKind,
    CompositeType,
    DomainType,
    Oid,
    PGAttribute,
    PGType,
    PGTypeRegister,
    PseudoType,
    ViewType,
)

from .structures.relation import ViewStore
from .structures.types import AbstractType, Array, Composite

type Column = PGAttribute


@dataclass(frozen=True)
class Table:
    columns: dict[str, Column]
    oid: Oid

    def maybe_null(self, col: str):
        return self.columns[col].nullable


@dataclass(frozen=True)
class View:
    columns: dict[str, Column]
    oid: Oid


def sources(register: PGTypeRegister) -> Generator[tuple[Oid, Table | View]]:
    for t in (_ for _ in register.values() if isinstance(_, CompositeType)):
        columns = {c.name: c for c in t.attributes}
        match t:
            case CompositeType(
                comp_kind=CompositeKind.TABLE
                | CompositeKind.PARTITIONED_TABLE
                | CompositeKind.FOREIGN_TABLE
            ):
                yield t.relid, Table(columns, t.oid)

            case ViewType():
                yield t.relid, View(columns, t.oid)


class Catalog:
    def __init__(self, pg_types: PGTypeRegister):
        self.views = ViewStore()
        self.relations = dict(sources(pg_types))

        self._types = pg_types
        self._abstract_types: dict[Oid, AbstractType] = {}

    def abstract_type(self, key: Oid) -> AbstractType:
        # rewritten tree: the tree gives a type's OID (vartype,
        # consttype, funcresulttype...); this gives its shape: scalar, array, composite
        # and its fields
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
                attnums = tuple(a.position for a in t.attributes)
                s = Composite(
                    tuple(
                        (a.name, self.abstract_type(a.attr_type)) for a in t.attributes
                    ),
                    key,
                    # a dropped attribute leaves a hole in the numbers
                    None if attnums == tuple(range(1, len(attnums) + 1)) else attnums,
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
