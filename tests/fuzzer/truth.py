"""Constant conditions for the generated truth tables (fuzzer/test_truth.py)."""

from __future__ import annotations

import itertools
import random
from typing import TYPE_CHECKING

from .general import Gen

if TYPE_CHECKING:
    from support.pipeline import Run

PATH = ("pz", "public")

V = ["1", "2", "NULL"]
CMP = ["=", "<>", "<", "<=", ">", ">="]
SUBQ = [
    "SELECT 1",
    "SELECT NULL::int",
    "SELECT 1 UNION ALL SELECT 2",
    "SELECT 1 UNION ALL SELECT NULL::int",
    "SELECT 2 UNION ALL SELECT NULL::int",
    "SELECT 1 WHERE false",
]
SUBQ2 = [
    "SELECT 1, 2",
    "SELECT 1, NULL::int",
    "SELECT NULL::int, NULL::int",
    "SELECT 1, 2 UNION ALL SELECT 2, NULL::int",
    "SELECT 1, 2 WHERE false",
]


def in_any_all():
    for x in V:
        for k in range(1, 4):
            for items in itertools.product(V, repeat=k):
                yield f"{x}::int IN ({', '.join(items)})"
                yield f"{x}::int NOT IN ({', '.join(items)})"
    for x, op, q in itertools.product(V, CMP, ["ANY", "ALL"]):
        for k in range(3):
            for items in itertools.product(V, repeat=k):
                arr = f"ARRAY[{', '.join(items)}]::int[]" if items else "ARRAY[]::int[]"
                yield f"{x}::int {op} {q} ({arr})"
        yield f"{x}::int {op} {q} (NULL::int[])"
        for sq in SUBQ:
            yield f"{x}::int {op} {q} ({sq})"
    for a, b in itertools.product(["1", "NULL::int"], repeat=2):
        for c, d in itertools.product(["1", "2", "NULL::int"], repeat=2):
            yield f"ROW({a}, {b}) IN (ROW({c}, {d}))"
            yield f"ROW({a}, {b}) NOT IN (ROW({c}, {d}), ROW(2, 2))"
            yield f"ROW({a}, {b}) = ANY (ARRAY[ROW({c}, {d})])"
            yield f"CAST(ROW({a}, {b}) AS pair) IN (CAST(ROW({c}, {d}) AS pair))"
            for op in CMP:
                yield f"ROW({a}, {b}) {op} ROW({c}, {d})"
                yield f"ROW(ROW({a}, {b}), 1) {op} ROW(ROW({c}, {d}), 1)"
        for op, q in itertools.product(CMP, ["ANY", "ALL"]):
            for sq in SUBQ2:
                yield f"ROW({a}, {b}) {op} {q} ({sq})"
        for sq in SUBQ2:
            yield f"ROW({a}, {b}) IN ({sq})"
            yield f"ROW({a}, {b}) NOT IN ({sq})"


LITS = ["1", "2", "1.4", "1.6", "2.4", "'1'", "'01'", "'2'", "NULL::int"]
OPS = ["=", "<>", "<", "<=", ">", ">="]


def coerced(seed: int, n: int) -> list[str]:
    r = random.Random(f"coerced:{seed}")

    def lit():
        return r.choice(LITS)

    def row(a: str, b: str) -> str:
        form = r.choice(
            [
                "ROW({a}, {b})::pair",
                "({a}, {b})::pair",
                "CAST(ROW({a}, {b}) AS pair)",
                "ROW({a}, {b})::pairdom",
                "ROW({a}, {b})",
                "ROW({a}, {b})::record",
            ]
        )
        return form.format(a=a, b=b)

    def plain(a: str, b: str) -> str:
        op = r.choice(OPS + ["IS DISTINCT FROM", "IS NOT DISTINCT FROM"])
        return r.choice([f"{a} {op} {b}", f"NOT ({a} {op} {b})"])

    def rowcond(a1: str, b1: str, a2: str, b2: str) -> str:
        op = r.choice(OPS + ["IS DISTINCT FROM", "IS NOT DISTINCT FROM"])
        left, right = row(a1, b1), row(a2, b2)
        return r.choice(
            [
                f"{left} {op} {right}",
                f"{left} IN ({right})",
                f"{left} IN ({right}, {row(lit(), lit())})",
                f"{left} NOT IN ({right})",
                f"{left} = ANY (ARRAY[{right}])",
                f"CASE {left} WHEN {right} THEN true ELSE false END",
                f"NULLIF({left}, {right}) IS NULL",
                f"({left}).a {r.choice(OPS)} ({right}).a",
            ]
        )

    out = []
    while len(out) < n:
        a1, b1, a2, b2 = lit(), lit(), lit(), lit()
        rc = rowcond(a1, b1, a2, b2)
        pc = plain(*r.choice([(a1, a2), (b1, b2), (a2, a1)]))
        out.append(
            r.choice(
                [
                    f"({rc}) AND ({pc})",
                    f"({rc}) OR ({pc})",
                    f"NOT ({rc}) AND ({pc})",
                    f"({rc}) AND NOT ({pc})",
                ]
            )
        )
    return out


def constant(seed: int, n: int) -> list[str]:
    gen = Gen(random.Random(f"constant:{seed}"), "casts" if seed % 2 else None)
    out = []
    while len(out) < n:
        gen.scope = []
        p = gen.bool_(gen.r.choice([1, 2, 2, 3]))
        if " s" not in p.replace(
            "SELECT", ""
        ):  # no subquery over a table: no FROM here
            out.append(p)
    return out


def case_problems(run: Run, value: object) -> list[str]:
    """CASE form: CASE WHEN P THEN 1 END is not NULL exactly when P is true, CASE WHEN NOT (P) ...
    when P is false, (P) is NULL when P is NULL; each claim must allow what PostgreSQL returns"""
    if run.status == "crash":
        return [f"the engine failed: {run.error}"]
    if run.status != "ok":
        return []
    out = []
    for claim, returned_null, label in zip(
        run.claims,
        (value is not True, value is not False, value is None),
        ("CASE WHEN P", "CASE WHEN NOT (P)", "(P)"),
    ):
        if returned_null and claim.null in ("NN", "⊥"):
            out.append(
                f"{label}: PostgreSQL returns NULL, the engine says {claim.null}"
            )
        if not returned_null and claim.null in ("NUL", "⊥"):
            out.append(
                f"{label}: PostgreSQL returns a value, the engine says {claim.null}"
            )
    return out
