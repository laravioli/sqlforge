from __future__ import annotations

from dataclasses import dataclass
from typing import Literal

from sqlforge.introspection.structures import Oid

type AbstractType = Composite | Array | Literal["scalar", "untyped", "unknown"]


@dataclass(frozen=True)
class Composite:
    fields: tuple[tuple[str, AbstractType], ...]
    oid: Oid | None = None
    attnums: tuple[int, ...] | None = None

    def __len__(self):
        return len(self.fields)

    def index(self, attnum: int) -> int:
        # a dropped attribute keeps its number
        return attnum - 1 if self.attnums is None else self.attnums.index(attnum)


@dataclass(frozen=True, slots=True)
class Array:
    elem: AbstractType
