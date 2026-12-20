from __future__ import annotations

from dataclasses import dataclass
from typing import Literal

type AbstractType = Composite | Array | Literal["scalar", "unknown"]


@dataclass(frozen=True)
class Composite:
    """a row type's shape: its live fields, (name, type) each, in number order, and their
    attribute numbers (a dropped attribute keeps its number: (1, 3) when the second was
    dropped, (1, 2) when the last was). No OID: a domain over a row type is a row of
    its base's shape, as PostgreSQL reads it with the base's layout (typcache.c,
    lookup_rowtype_tupdesc_domain), and two values of one shape merge field by field"""

    fields: tuple[tuple[str, AbstractType], ...]
    attnums: tuple[int, ...]

    @staticmethod
    def positional(fields: tuple[tuple[str, AbstractType], ...]) -> Composite:
        return Composite(fields, tuple(range(1, len(fields) + 1)))

    def index(self, attnum: int) -> int:
        return self.attnums.index(attnum)


@dataclass(frozen=True, slots=True)
class Array:
    elem: AbstractType
