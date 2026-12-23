from __future__ import annotations

from dataclasses import dataclass
from typing import Literal

type Shape = Composite | Array | Literal["scalar", "unknown"]


@dataclass(frozen=True)
class Composite:
    fields: tuple[tuple[str, Shape], ...]
    attnums: tuple[int, ...]

    @staticmethod
    def positional(fields: tuple[tuple[str, Shape], ...]) -> Composite:
        return Composite(fields, tuple(range(1, len(fields) + 1)))


@dataclass(frozen=True, slots=True)
class Array:
    elem: Shape
