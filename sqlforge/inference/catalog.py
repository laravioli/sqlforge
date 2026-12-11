from __future__ import annotations

from collections.abc import Generator
from dataclasses import dataclass
from typing import NewType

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

PGKey = NewType("PGKey", tuple[str | None, str])


type Column = PGAttribute

DEFAULT_SEARCH_PATH = ("pg_catalog", "public")


@dataclass(frozen=True)
class Table:
    ns: str
    name: str
    columns: dict[str, Column]
    oid: Oid

    def maybe_null(self, col: str):
        return self.columns[col].nullable


@dataclass(frozen=True)
class View:
    ns: str
    name: str
    columns: dict[str, Column]
    oid: Oid
    query: str


def sources(register: PGTypeRegister) -> Generator[Table | View]:
    for t in (_ for _ in register.values() if isinstance(_, CompositeType)):
        columns = {c.name: c for c in t.attributes}
        match t:
            case CompositeType(
                comp_kind=CompositeKind.TABLE
                | CompositeKind.PARTITIONED_TABLE
                | CompositeKind.FOREIGN_TABLE
            ):
                yield Table(t.ns, t.name, columns, t.oid)

            case ViewType():
                yield View(t.ns, t.name, columns, t.oid, t.query)


class Catalog:
    def __init__(self, pg_types: PGTypeRegister, search_path=DEFAULT_SEARCH_PATH):
        self.search_path: tuple[str, ...] = (
            search_path  # TODO: would need an override in config
        )
        self.views = ViewStore()

        self._types = pg_types
        self._types_by_name: dict[tuple[str, str], PGType] = {
            (t.ns, t.name): t for t in pg_types.values()
        }
        self._sources: dict[tuple[str, str], Table | View] = {
            (s.ns, s.name): s for s in sources(pg_types)
        }
        self._abstract_types: dict[Oid, AbstractType] = {}

    def _resolve[T](
        self, types: dict[tuple[str, str], T], ns: str | None, typ: str
    ) -> T | None:
        spaces = (ns,) if ns else self.search_path
        return next((t for s in spaces if (t := types.get((s, typ))) is not None), None)

    def pg_type(self, key: PGKey):
        """
        resolve (ns,type) as a postgres type
        """
        return self._resolve(self._types_by_name, key[0], key[1])

    def base_type(self, key: PGKey) -> PGType | None:
        """
        resolve (ns,type) as a postgres type, under its domains
        """
        found = self.pg_type(key)
        return None if found is None else self._unwrap_domain(found.oid)

    def source(self, key: PGKey):
        """
        resolve (ns,type) as a source
        """
        return self._resolve(self._sources, key[0], key[1])

    def abstract_type(self, key: int | PGKey) -> AbstractType:
        if not isinstance(key, int):
            pg_type = self.pg_type(key)
            if pg_type is None:
                return "unknown"
            key = pg_type.oid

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
                    key,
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
