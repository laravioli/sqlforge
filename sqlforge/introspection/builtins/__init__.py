from __future__ import annotations

from dataclasses import dataclass
from enum import StrEnum
from importlib import import_module
from typing import Literal

from msgspec import Struct


@dataclass(frozen=True)
class Builtins:
    functions: dict[int, FnNull]
    aggregates: dict[int, AggNull]
    window_functions: dict[int, WindowNull]
    fetch_strict: frozenset[int]
    set_returning: dict[int, SRFNull]

    @classmethod
    def load(cls, major: int) -> Builtins:
        generated = import_module(f"{__name__}.pg{major}")
        hand = import_module(f"{__name__}.pg{major}_hand")

        never: dict[int, FnNull] = dict.fromkeys(
            generated.NEVER_NULL | {e.oid for e in hand.NEVER_NULL}, "never_null"
        )
        functions = never | {e.oid: e.rule for e in hand.NULL_WHEN}
        return cls(
            functions=functions,
            aggregates={e.oid: e.rule for e in hand.AGGREGATES},
            window_functions=dict.fromkeys(
                generated.NEVER_NULL_WINDOW_FUNCTIONS, WindowNull.NEVER
            )
            | {e.oid: e.rule for e in hand.WINDOW_FUNCTIONS},
            fetch_strict=frozenset(e.oid for e in hand.FETCH_STRICT),
            set_returning=dict.fromkeys(
                generated.NEVER_NULL_SET_RETURNING, SRFNull.never_at(0)
            )
            | {e.oid: e.rule for e in hand.SET_RETURNING},
        )


@dataclass(frozen=True)
class Entry:
    oid: int
    signature: str
    read: dict[str, str]  # sha-256 of read functions
    why: str


@dataclass(frozen=True)
class RuleEntry[R: AggNull | NullWhen | SRFNull | WindowNull](Entry):
    rule: R


# ╔══════════════════════════════════════╗
# ║          Function                    ║
# ╚══════════════════════════════════════╝

type FnNull = NullWhen | Literal["never_null"]


class NullWhen(Struct, frozen=True, tag=True):
    args: tuple[int, ...]
    all: bool

    @classmethod
    def any_of(cls, *args: int) -> NullWhen:
        return cls(args, False)

    @classmethod
    def all_of(cls, *args: int) -> NullWhen:
        return cls(args, True)


# ╔══════════════════════════════════════╗
# ║          SRF                         ║
# ╚══════════════════════════════════════╝


class SRFNull(Struct, frozen=True, tag=True):
    never: tuple[int, ...]

    @classmethod
    def never_at(cls, *columns: int) -> SRFNull:
        return cls(columns)


# ╔══════════════════════════════════════╗
# ║          Aggregate                   ║
# ╚══════════════════════════════════════╝

type AggNull = NoRowWith | NoRowWithAll | Literal["never_null"]


class NoRowWith(Struct, frozen=True, tag=True):
    """NULL when there are no rows, or every row has a NULL in one of these arguments."""

    args: tuple[int, ...]

    @classmethod
    def on_no_row(cls) -> NoRowWith:
        return cls(())

    @classmethod
    def on_no_values(cls, *args: int) -> NoRowWith:
        return cls(args)


class NoRowWithAll(Struct, frozen=True, tag=True):
    """NULL when there are no rows, or every row has a NULL in one of its arguments."""


# ╔══════════════════════════════════════╗
# ║          Window                      ║
# ╚══════════════════════════════════════╝


class WindowNull(StrEnum):
    NEVER = "never"
    FRAME_ROW = "frame_row"
    PARTITION_ROW = "partition_row"
    ROW_OR_DEFAULT = "row_or_default"
