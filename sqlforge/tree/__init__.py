from __future__ import annotations

from msgspec import ValidationError, convert

from ._reader import TreeError, parse
from .nodes import Query

__all__ = ["SUPPORTED_MAJORS", "TreeError", "decode"]

SUPPORTED_MAJORS = frozenset({18})


def decode(text: str) -> Query:
    try:
        return convert(parse(text), Query, strict=False)
    except ValidationError as e:
        raise TreeError(str(e)) from None
