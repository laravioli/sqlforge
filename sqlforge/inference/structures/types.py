from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass
from functools import cached_property
from typing import Literal

from sqlforge.inference.exception import Unsupported
from sqlforge.introspection.structures import Oid

type AbstractType = Composite | Array | Literal["scalar", "untyped", "unknown"]


@dataclass(frozen=True)
class Composite:
    fields: tuple[tuple[str, AbstractType], ...]
    oid: Oid | None = None

    @cached_property
    def _names(self):
        return tuple(n for (n, _) in self.fields)

    def index(self, field: str):
        try:
            return self._names.index(field)
        except ValueError:
            raise Unsupported()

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
