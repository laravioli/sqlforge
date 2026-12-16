"""Trees written as PostgreSQL writes them (outfuncs.c), for the reader's round trips: an
independent writer, so that the reader isn't checked against itself."""

from __future__ import annotations

import random
from enum import IntEnum
from typing import get_args

from msgspec.structs import fields

from sqlforge.tree.nodes import Node

DIGITS = "0123456789"


def out_token(s: str | None) -> str:
    """outfuncs.c's outToken: NULL is <>, "" the empty string; a backslash protects a
    first character the reader would take for another token (<, ", a digit, a sign
    before a digit or a dot), and anywhere a delimiter or a backslash"""
    if s is None:
        return "<>"
    if s == "":
        return '""'
    first = s[0] in '<"' + DIGITS or (
        s[0] in "+-" and len(s) > 1 and (s[1] in DIGITS or s[1] == ".")
    )
    return ("\\" if first else "") + "".join(
        "\\" + c if c in " \n\t(){}\\" else c for c in s
    )


def write(value: object, rng: random.Random) -> str:
    """a value as outNode writes it; rng picks between the ways a list of integers can be
    written ((1 2) as Integer nodes, or (i 1 2))"""
    match value:
        case Node():
            return node(value, rng)
        case None:
            return "<>"
        case bool():
            return "true" if value else "false"
        case int():
            return str(int(value))
        case float():
            return repr(value)
        case str():  # a String node (_outString): quoted, the empty one too
            return f'"{out_token(value) if value else ""}"'
        case bytes():  # a constant's value (outDatum), each byte a signed char
            signed = (b - 256 if b > 127 else b for b in value)
            return f"{len(value)} [ {' '.join(map(str, signed))} ]"
        case frozenset():  # outBitmapset
            return "(b" + "".join(f" {m}" for m in sorted(value)) + ")"
        case tuple() if (
            value and all(type(v) is int for v in value) and rng.random() < 0.5
        ):
            return "(i" + "".join(f" {v}" for v in value) + ")"
        case tuple():
            return "(" + " ".join(write(v, rng) for v in value) + ")"
    raise TypeError(value)


def node(n: Node, rng: random.Random) -> str:
    """{LABEL :field value ...}: a string field by outToken, a word (Literal) bare"""
    out = [type(n).__name__.upper()]
    for f in fields(n):
        v = getattr(n, f.name)
        if str in (get_args(f.type) or (f.type,)):
            text = out_token(v)
        elif isinstance(v, IntEnum):
            text = str(int(v))
        elif isinstance(v, str):
            text = v
        else:
            text = write(v, rng)
        out.append(f":{f.name} {text}")
    return "{" + " ".join(out) + "}"
