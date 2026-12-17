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


# a column's claims, from the most precise: ⊥ (no row) below NN and NUL, both below ⊤.
# Each claim's set: the claims at or above it, those that allow all it allows
_AT_LEAST = {
    "⊥": {"⊥", "NN", "NUL", "⊤"},
    "NN": {"NN", "⊤"},
    "NUL": {"NUL", "⊤"},
    "⊤": {"⊤"},
}

# a claim against the perfect one (README.md, "Precision"): equal, above it (a gap of one
# of three kinds), or below or beside it (it excludes what can happen)
PERFECT, UNSOUND = "perfect", "unsound"
NO_ROW = "a row where none"  # NN, NUL or ⊤ where the query returns no row (⊥)
MAYBE = "⊤ where sharper"  # ⊤ where NN or NUL is right
DETAIL = "table or elements"  # the nullability right, @schema.table or [...] not
GAPS = (NO_ROW, MAYBE, DETAIL)


def column(want: Claim, got: Claim) -> str:
    """got against the perfect want: PERFECT, a gap's kind or UNSOUND (the table and the
    elements judged when want writes them, as agrees does)"""
    if got.null not in _AT_LEAST[want.null]:
        return UNSOUND
    # a row of another table than the one each value is a row of
    if want.stored and got.stored not in (None, want.stored):
        return UNSOUND
    match want.elem, got.elem:
        case None, _:
            inner = PERFECT
        case Claim(), None:
            inner = DETAIL
        case Claim() as w, Claim() as g:
            inner = column(w, g)
    if inner == UNSOUND:
        return UNSOUND
    if got.null != want.null:
        return NO_ROW if want.null == "⊥" else MAYBE
    if (want.stored and got.stored is None) or inner != PERFECT:
        return DETAIL
    return PERFECT


def judge(want: list[Claim], got: list[Claim]) -> str:
    """a query's claims against its perfect ones, column by column: UNSOUND if one
    column is, else its first gap's kind in GAPS' order, else PERFECT"""
    verdicts = {column(w, g) for w, g in zip(want, got)}
    if UNSOUND in verdicts:
        return UNSOUND
    return next((gap for gap in GAPS if gap in verdicts), PERFECT)


# the engine analysed nothing (every column ⊤): the gap is named by its status
NOT_ANALYSED = ("unsupported", "bypassed")
KINDS = (*GAPS, *NOT_ANALYSED)


def precision(want: list[Claim], got: list[Claim], status: str) -> str:
    """judge's verdict, a gap of a query the engine didn't analyse named by its status"""
    verdict = judge(want, got)
    return status if verdict in GAPS and status in NOT_ANALYSED else verdict


def as_precise(new: Claim, old: Claim) -> bool:
    """new allows nothing old excludes: at or below it in the lattice, the table and the
    elements kept when old claims them"""
    if old.null not in _AT_LEAST[new.null]:
        return False
    if old.stored and new.stored != old.stored:
        return False
    return old.elem is None or (new.elem is not None and as_precise(new.elem, old.elem))


def compare(new: str, old: str) -> str:
    """a query's claims against those recorded: "same", "more precise" or "less
    precise" (a column less precise, or another number of columns)"""
    if new == old:
        return "same"
    news, olds = parse(new), parse(old)
    if len(news) == len(olds) and all(map(as_precise, news, olds)):
        return "more precise"
    return "less precise"


def show(claims: list[Claim]) -> str:
    return " ".join(map(str, claims))
