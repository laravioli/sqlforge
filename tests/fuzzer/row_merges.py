"""Constant rows whose fields have different types, merged and read back."""

from __future__ import annotations

import random

PATH = ()

FIELDS = ["NULL::int", "NULL", "1", "2", "'x'::text", "NULL::text"]


class Gen:
    def __init__(self, rng: random.Random):
        self.rng = rng

    def pick[T](self, *xs: T) -> T:
        return self.rng.choice(xs)

    def record(self) -> str:
        return f"(SELECT {self.pick(*FIELDS)} AS k, {self.pick(*FIELDS)} AS j)"

    def test(self, row: str, depth: int = 0) -> str:
        p = self.pick(
            f"{row} IS NULL",
            f"{row} IS NOT NULL",
            f"NOT ({row} IS NULL)",
            f"NOT ({row} IS NOT NULL)",
            f"({row}).k IS NULL",
            f"({row}).j IS NOT NULL",
        )
        if depth == 0 and self.rng.random() < 0.4:
            p = f"({p}) {self.pick('AND', 'OR')} ({self.test(row, 1)})"
        return p

    def row(self, depth: int = 0) -> str:
        if depth >= 2 or self.rng.random() < 0.3:
            return self.pick("a", "b", "c", "(w).inner_row")
        x, y = self.row(depth + 1), self.row(depth + 1)
        return self.pick(
            f"CASE WHEN {self.test(x)} THEN {x} ELSE {y} END",
            f"CASE WHEN {self.test(x)} THEN {x} END",
            f"COALESCE({x}, {y})",
            f"NULLIF({x}, {y})",
            f"({self.array(depth + 1)})[{self.pick(1, 2)}]",
        )

    def array(self, depth: int) -> str:
        x, y = self.row(depth + 1), self.row(depth + 1)
        return self.pick(
            f"ARRAY[{x}, {y}]",
            f"ARRAY[{x}]",
            f"CASE WHEN {self.test(x)} THEN ARRAY[{x}] ELSE ARRAY[{y}] END",
            f"COALESCE(ARRAY[{x}], ARRAY[{y}])",
        )

    def query(self) -> str:
        rows = f"{self.record()} a, {self.record()} b, {self.record()} c"
        rows += f", (SELECT inner_row FROM {self.record()} inner_row) w"
        inner = f"SELECT {self.row()} AS r FROM {rows}"
        if self.rng.random() < 0.3:
            inner += f" UNION ALL SELECT {self.row()} FROM {rows}"
        outputs = self.rng.sample(
            [
                "1 AS one",
                "x.r AS r",
                "(x.r).k AS k",
                "(x.r).j AS j",
                "x.r IS NULL AS n",
                "CASE WHEN x.r IS NOT NULL THEN 1 END AS s",
            ],
            3,
        )
        where = f" WHERE {self.test('x.r')}" if self.rng.random() < 0.7 else ""
        return f"SELECT {', '.join(outputs)} FROM ({inner}) x{where}"


def generate(seed: int, n: int) -> list[str]:
    rng = random.Random("row_merges:" + str(seed))
    return [q for q in (Gen(rng).query() for _ in range(n)) if "--" not in q]
