from __future__ import annotations

from collections.abc import Callable
from dataclasses import dataclass

from sqlforge.inference.context import Formula

from .types import AbstractType


@dataclass(frozen=True, slots=True)
class Col:
    null: Formula
    type: AbstractType

    def map(self, f: Callable[[Formula], Formula]) -> Col:  # rename, copy, pad
        return Col(f(self.null), self.type)
