from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass
from typing import Literal

from sqlforge.introspection.structures import Oid

type AbstractType = Composite | Array | Literal["scalar", "untyped", "unknown"]


@dataclass(frozen=True)
class Composite:
    fields: tuple[tuple[str, AbstractType], ...]
    oid: Oid | None = None

    def __len__(self):
        return len(self.fields)


@dataclass(frozen=True, slots=True)
class Array:
    elem: AbstractType


def common_type(types: Iterable[AbstractType]) -> AbstractType:
    ts = set(types)
    known = ts - {"untyped", "unknown"}
    if len(known) == 1:
        return known.pop()
    return "scalar" if ts <= {"untyped"} else "unknown"
