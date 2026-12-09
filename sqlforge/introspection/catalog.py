from __future__ import annotations

from collections.abc import Generator
from dataclasses import dataclass

from .structures import *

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

    @property
    def names(self) -> list[str]:
        return [c for c in self.columns]


@dataclass(frozen=True)
class View:
    ns: str
    name: str
    columns: dict[str, Column]
    oid: Oid
    query: str


def composite_types(register: PGTypeRegister):
    return (t for t in register.values() if isinstance(t, CompositeType))


def sources(register: PGTypeRegister) -> Generator[Table | View]:
    for t in composite_types(register):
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
