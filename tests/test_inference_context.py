"""Specific: Context.substitute agrees with bdd.let (no SQL)."""

from __future__ import annotations

import itertools
import logging
from types import ModuleType

import pytest

# cudd is dd's C extension: pyright reads no symbol of it
from dd import autoref, cudd  # pyright: ignore[reportAttributeAccessIssue]

from sqlforge.inference.context import Context

DEFINITIONS = [
    {},
    {"x": "y"},
    {"x": "y", "y": "x"},
    {"x": "~z"},
    {"x": "TRUE"},
    {"x": "FALSE", "z": "y & x"},
    {"y": "x | z"},
    {"x": "y", "y": "z", "z": "x"},
    {"z": "~z"},
]


@pytest.mark.parametrize("backend", [cudd, autoref], ids=["cudd", "autoref"])
def test_substitute_is_let(backend: ModuleType) -> None:
    logging.disable(logging.WARNING)  # let({}, f) logs a warning
    ctx = Context()
    ctx.bdd = b = backend.BDD()
    b.declare("x", "y", "z")
    x, y, z = b.var("x"), b.var("y"), b.var("z")
    functions = []
    # every function of x, y, z: one bit of `table` per row of its truth table
    for table in range(256):
        f = b.false
        for i, (vx, vy, vz) in enumerate(itertools.product((0, 1), repeat=3)):
            if table >> i & 1:
                f |= (x if vx else ~x) & (y if vy else ~y) & (z if vz else ~z)
        functions.append(f)
    bad = []
    for f, d in itertools.product(functions, DEFINITIONS):
        defs = {k: b.add_expr(v) for k, v in d.items()}
        want = b.let(defs, f) if defs else f
        if ctx.substitute(defs, f) != want:
            bad.append(f"{f.to_expr()} with {d}")
    logging.disable(logging.NOTSET)
    assert not bad, f"{len(bad)} differ from let: {bad[:5]}"
