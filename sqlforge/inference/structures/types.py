from __future__ import annotations

from dataclasses import dataclass
from typing import Literal

from sqlforge.introspection.structures import Oid

type AbstractType = Composite | Array | Literal["scalar", "untyped", "unknown"]


@dataclass(frozen=True)
class Composite:
    fields: tuple[tuple[str, AbstractType], ...]
    oid: Oid | None = None

    def __len__(self):
        # rewritten tree: unused today; a RowExpr of a type with a
        # dropped column holds more arguments than the type has fields (query_tree_ext
        # compares the two)
        return len(self.fields)


@dataclass(frozen=True, slots=True)
class Array:
    elem: AbstractType
