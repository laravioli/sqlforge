"""What the engine says about an output column, as text: NN, NUL, ⊤, ⊥ (README.md)."""

from __future__ import annotations

import re
from dataclasses import dataclass

from sqlforge.inference.structures.result import ColumnResult
from sqlforge.introspection.structures import PGTypeRegister


@dataclass(frozen=True)
class Claim:
    null: str  # NN, NUL, ⊤ or ⊥
    stored: str | None = None  # schema.table when the value is a row of it
    elem: Claim | None = None  # an array's elements

    def __str__(self) -> str:
        stored = f"@{self.stored}" if self.stored else ""
        return self.null + stored + (f"[{self.elem}]" if self.elem else "")


def of(col: ColumnResult, types: PGTypeRegister) -> Claim:
    stored = None
    if col.stored is not None:
        t = types.get(col.stored)
        stored = f"{t.ns}.{t.name}" if t is not None else str(col.stored)
    return Claim(repr(col.nullability), stored)


_TOKEN = re.compile(r"(NN|NUL|⊤|⊥)(?:@([\w.\"]+))?")


def parse(text: str) -> list[Claim]:
    """'NN ⊤[NN@fz.acct]' -> [Claim('NN'), Claim('⊤', None, Claim('NN', 'fz.acct'))]"""
    out, i, text = [], 0, text.strip()
    while i < len(text):
        if text[i].isspace():
            i += 1
            continue
        claim, i = _one(text, i)
        out.append(claim)
    return out


def _one(text: str, i: int) -> tuple[Claim, int]:
    m = _TOKEN.match(text, i)
    if not m:
        raise ValueError(f"bad claim at {text[i:]!r}")
    i, elem = m.end(), None
    if i < len(text) and text[i] == "[":
        elem, i = _one(text, i + 1)
        if text[i : i + 1] != "]":
            raise ValueError(f"missing ] in {text!r}")
        i += 1
    return Claim(m[1], m[2], elem), i


def agrees(want: Claim, got: Claim) -> bool:
    """got says what want writes (the table and the elements only when want writes them)"""
    if want.null != got.null or (want.stored and want.stored != got.stored):
        return False
    return want.elem is None or (got.elem is not None and agrees(want.elem, got.elem))


def agree(want: list[Claim], got: list[Claim]) -> bool:
    return len(want) == len(got) and all(agrees(w, g) for w, g in zip(want, got))


def show(claims: list[Claim]) -> str:
    return " ".join(map(str, claims))
