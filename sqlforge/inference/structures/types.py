from __future__ import annotations

from dataclasses import dataclass
from typing import Literal

from sqlforge.introspection.structures import Oid

type AbstractType = Composite | Array | Literal["scalar", "untyped", "unknown"]


@dataclass(frozen=True, slots=True)
class Composite:
    fields: tuple[tuple[str, AbstractType], ...]
    oid: Oid | None = None

    def __len__(self):
        return len(self.fields)

    def field_type(self, field: str | int) -> AbstractType:
        match field:
            case int():
                return self.fields[field][1]
            case str():
                for i, (n, _) in enumerate(self.fields):
                    if n == field:
                        return self.fields[i][1]
                assert False


@dataclass(frozen=True, slots=True)
class Array:
    elem: AbstractType
