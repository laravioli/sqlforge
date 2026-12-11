from __future__ import annotations

from dataclasses import dataclass
from functools import cached_property

from sqlforge.introspection.structures import Oid, PreparedSQL


@dataclass(frozen=True, slots=True)
class Nullability:
    may_null: bool
    may_value: bool

    @property
    def is_bottom(self) -> bool:
        return not (self.may_null or self.may_value)

    def python(self, base: str) -> str:
        if base == "typing.Any":
            return base

        if self.is_bottom:
            return "typing.Never"

        if not self.may_value:
            return "None"

        return f"{base} | None" if self.may_null else base

    def __repr__(self) -> str:
        return {
            (False, False): "⊥",
            (False, True): "NN",
            (True, False): "NUL",
            (True, True): "⊤",
        }[(self.may_null, self.may_value)]


MAYBE_NULL = Nullability(True, True)


@dataclass(frozen=True, slots=True)
class ColumnResult:
    nullability: Nullability
    stored: Oid | None = None


@dataclass(frozen=True, slots=True)
class Analysis:
    columns: tuple[ColumnResult, ...]
    bypassed: bool
    error: str | None = None
    internal: bool = False


@dataclass
class AnalyzedSQL:
    source: PreparedSQL
    analysis: Analysis

    @cached_property
    def name(self):
        return self.source.name

    @cached_property
    def origin(self):
        return self.source.origin
