"""The evaluator's differential fuzzer: recursive expressions over pz."""

from __future__ import annotations

import random
from collections.abc import Callable
from typing import ClassVar

PATH = ("pz", "public")


def generate(seed: int, n: int) -> list[str]:
    """n queries: half the plain shape (one FROM, WHERE, select list), half the general shapes"""
    gen = Gen(random.Random(f"general:{seed}"))
    return [gen.general() if i % 2 else gen.query() for i in range(n)]


def generate_casts(seed: int, n: int) -> list[str]:
    """the same, with conditions weighted towards rows and casts (fuzz_update.py --focus casts)"""
    gen = Gen(random.Random(f"general-casts:{seed}"), "casts")
    return [gen.query() for _ in range(n)]


COLS = {
    "t1": {
        "int": ["id", "a", "b"],
        "text": ["c", "d"],
        "pair": ["p", "q"],
        "bool": ["bo"],
        "arr": ["arr"],
    },
    "t2": {"int": ["id", "a", "b", "n"], "text": ["c"], "pair": ["p"], "triple": ["x"]},
    "td": {"int": ["id", "a", "b"]},
}
OPS = ["=", "<>", "<", "<=", ">", ">="]


class Gen:
    def __init__(self, rng: random.Random, focus: str | None = None):
        self.r = rng
        self.focus = focus
        self.scope: list[tuple[str, str]] = []  # (alias, table)
        self.n = 0
        self.cols = {t: {k: list(v) for k, v in c.items()} for t, c in COLS.items()}

    def pick[T](self, *options: T) -> T:
        return self.r.choice(options)

    def chance(self, p: float) -> bool:
        return self.r.random() < p

    def col(self, kind: str) -> str | None:
        found = [f"{a}.{c}" for a, t in self.scope for c in self.cols[t].get(kind, [])]
        return self.r.choice(found) if found else None

    def sub(self, body: Callable[[str, str], str]) -> str:
        """a subquery over a fresh alias of t2 or td, correlated or not"""
        self.n += 1
        table, alias = self.pick("t2", "td", "t2"), f"s{self.n}"
        self.scope.append((alias, table))
        try:
            return body(alias, table)
        finally:
            self.scope.pop()

    def outer(self, left: str, body: Callable[[str, str], str]) -> str:
        """`left <body over a subquery>`, left generated outside the subquery's scope"""
        return f"{left} {self.sub(body)}"

    # ints
    def int_(self, d: int) -> str:
        leaves = [
            lambda: self.col("int") or "1",
            lambda: self.pick("0", "1", "2"),
            lambda: "NULL::int",
            lambda: f"({self.col('pair') or 'ROW(1,2)::pair'}).{self.pick('a', 'b')}",
        ]
        if d <= 0:
            return self.pick(*leaves)()
        d -= 1
        nodes = leaves + [
            lambda: f"({self.int_(d)} {self.pick('+', '*', '-')} {self.int_(d)})",
            lambda: f"(-{self.int_(d)})",
            lambda: (
                f"CASE WHEN {self.bool_(d)} THEN {self.int_(d)} ELSE {self.int_(d)} END"
            ),
            lambda: f"CASE {self.int_(d)} WHEN {self.int_(d)} THEN {self.int_(d)} END",
            lambda: f"COALESCE({self.int_(d)}, {self.int_(d)})",
            lambda: f"NULLIF({self.int_(d)}, {self.int_(d)})",
            lambda: f"{self.pick('GREATEST', 'LEAST')}({self.int_(d)}, {self.int_(d)})",
            lambda: self.sub(
                lambda s, t: (
                    f"(SELECT {self.int_(d)} FROM {t} {s} WHERE {self.bool_(d)} LIMIT 1)"
                )
            ),
            lambda: self.sub(
                lambda s, t: f"(SELECT count(*) FROM {t} {s} WHERE {self.bool_(d)})"
            ),
            lambda: (
                f"{self.int_(d)}::{self.pick('bigint', 'int', 'smallint', 'numeric', 'int4')}"
            ),
            lambda: f"({self.int_(d)})::text::int",
            lambda: (
                f"(ROW({self.int_(d)}, {self.int_(d)})::pair).{self.pick('a', 'b')}"
            ),
            lambda: f"({self.pair(d)}).{self.pick('a', 'b')}",
            lambda: f"(ROW({self.int_(d)}, {self.int_(d)})).f{self.pick(1, 2)}",
            lambda: "((t2.x).z).a" if ("t2", "t2") in self.scope else "2",
            lambda: f"length({self.text(d)})",
        ]
        return self.pick(*nodes)()

    # texts
    def text(self, d: int) -> str:
        leaves = [
            lambda: self.col("text") or "'z'",
            lambda: self.pick("'a'", "''"),
            lambda: "NULL::text",
        ]
        if d <= 0:
            return self.pick(*leaves)()
        d -= 1
        nodes = leaves + [
            lambda: f"{self.int_(d)}::text",
            lambda: f"({self.text(d)} || {self.text(d)})",
            lambda: f"COALESCE({self.text(d)}, {self.text(d)})",
            lambda: f"CASE WHEN {self.bool_(d)} THEN {self.text(d)} END",
            lambda: f"{self.pair(d)}::text",
            lambda: f"ROW({self.int_(d)}, {self.int_(d)})::text",
            lambda: f"{self.int_(d)}::varchar(3)",
            lambda: f"({self.col('triple')}).y" if self.col("triple") else "'y'",
            lambda: self.sub(
                lambda s, t: (
                    f"(SELECT {self.text(d) if t == 't2' else 'NULL::text'} FROM {t} {s} LIMIT 1)"
                )
            ),
            lambda: f"NULLIF({self.text(d)}, {self.text(d)})",
        ]
        return self.pick(*nodes)()

    # composites
    def pair(self, d: int) -> str:
        leaves = [
            lambda: self.col("pair") or "ROW(1,2)::pair",
            lambda: "NULL::pair",
            lambda: self.pick("'(1,)'::pair", "'(1,2)'::pair", "'(,)'::pair"),
        ]
        if d <= 0:
            return self.pick(*leaves)()
        d -= 1
        nodes = leaves + [
            lambda: f"ROW({self.int_(d)}, {self.int_(d)})::pair",
            lambda: f"CAST(ROW({self.int_(d)}, {self.int_(d)}) AS pair)",
            lambda: f"COALESCE({self.pair(d)}, {self.pair(d)})",
            lambda: (
                f"CASE WHEN {self.bool_(d)} THEN {self.pair(d)} ELSE {self.pair(d)} END"
            ),
            lambda: f"NULLIF({self.pair(d)}, {self.pair(d)})",
            lambda: (
                f"({self.col('triple')}).z" if self.col("triple") else "ROW(2,2)::pair"
            ),
            lambda: self.sub(
                lambda s, t: (
                    f"(SELECT {s}.p FROM t2 {s} WHERE {self.bool_(d)} LIMIT 1)"
                    if t == "t2"
                    else "NULL::pair"
                )
            ),
            lambda: f"ROW({self.int_(d)}, {self.int_(d)})::pairdom::pair",
            lambda: (
                f"({self.text(d)} || '')::text::pair"
                if self.chance(0.1)
                else "ROW(1,NULL)::pair"
            ),
        ]
        return self.pick(*nodes)()

    def row(self, d: int) -> str:  # a row constructor of two ints, maybe cast
        r = self.pick(
            f"ROW({self.int_(d)}, {self.int_(d)})", f"({self.int_(d)}, {self.int_(d)})"
        )
        return self.pick(
            r, r, f"{r}::pair", f"{r}::record", f"{r}::pair::record", f"{r}::pairdom"
        )

    def value(self, d: int) -> str:  # anything, for IS NULL and friends
        options = [self.int_, self.text, self.pair, self.row, self.pair, self.row]
        v = self.pick(*options)(d)
        if self.chance(0.15) and self.scope:
            v = self.pick(*[a for a, _ in self.scope])
        if self.chance(0.1) and self.col("triple"):
            v = self.col("triple") or v
        return v

    # conditions
    def bool_(self, d: int) -> str:
        leaves = [
            lambda: self.col("bool") or "true",
            lambda: self.pick("true", "false"),
            lambda: "NULL::bool",
            lambda: f"{self.col('int') or '1'} IS {self.pick('', 'NOT ')}NULL",
        ]
        if d <= 0:
            return self.pick(*leaves)()
        d -= 1
        rows = self.focus == "casts"
        nodes = leaves + [
            lambda: f"{self.int_(d)} {self.pick(*OPS)} {self.int_(d)}",
            lambda: f"{self.text(d)} {self.pick('=', '<>', '<')} {self.text(d)}",
            lambda: (
                f"{self.text(d)} {self.pick('LIKE', 'NOT LIKE', 'ILIKE', '~')} {self.pick(repr('a%'), repr('%'), self.text(d))}"
            ),
            lambda: f"({self.value(d)}) IS {self.pick('', 'NOT ')}NULL",
            lambda: f"({self.value(d)}) IS {self.pick('', 'NOT ')}NULL",
            lambda: (
                f"{self.int_(d)} IS {self.pick('', 'NOT ')}DISTINCT FROM {self.int_(d)}"
            ),
            lambda: (
                f"{self.row(d)} IS {self.pick('', 'NOT ')}DISTINCT FROM {self.row(d)}"
            ),
            lambda: (
                f"{self.int_(d)} {self.pick('IN', 'NOT IN')} ({', '.join(self.int_(d) for _ in range(self.r.randint(1, 3)))})"
            ),
            lambda: (
                f"{self.row(d)} {self.pick('IN', 'NOT IN')} ({', '.join(self.row(d) for _ in range(self.r.randint(1, 3)))})"
            ),
            lambda: (
                f"{self.pair(d)} {self.pick('IN', 'NOT IN')} ({', '.join(self.pair(d) for _ in range(self.r.randint(1, 3)))})"
            ),
            lambda: (
                f"{self.int_(d)} {self.pick(*OPS)} {self.pick('ANY', 'ALL', 'SOME')} (ARRAY[{self.int_(d)}, {self.int_(d)}])"
            ),
            lambda: (
                f"{self.int_(d)} {self.pick('=', '<>', '<')} {self.pick('ANY', 'ALL')} ({self.col('arr') or 'ARRAY[1]'})"
            ),
            lambda: self.outer(
                self.int_(d),
                lambda s, t: (
                    f"{self.pick(*OPS)} {self.pick('ANY', 'ALL')} (SELECT {self.int_(d)} FROM {t} {s} WHERE {self.bool_(d)})"
                ),
            ),
            lambda: self.outer(
                self.int_(d),
                lambda s, t: (
                    f"{self.pick('IN', 'NOT IN')} (SELECT {self.int_(d)} FROM {t} {s})"
                ),
            ),
            lambda: self.outer(
                self.row(d),
                lambda s, t: (
                    f"{self.pick('=', '<>', '<', '>=')} {self.pick('ANY', 'ALL')} (SELECT {self.int_(d)}, {self.int_(d)} FROM {t} {s} WHERE {self.bool_(d)})"
                ),
            ),
            lambda: self.outer(
                self.row(d),
                lambda s, t: (
                    f"{self.pick('IN', 'NOT IN')} (SELECT {self.int_(d)}, {self.int_(d)} FROM {t} {s})"
                ),
            ),
            lambda: f"{self.row(d)} {self.pick(*OPS)} {self.row(d)}",
            lambda: (
                f"ROW({self.int_(d)}, {self.int_(d)}) {self.pick(*OPS)} ROW({self.int_(d)}, {self.int_(d)})"
            ),
            lambda: self.outer(
                f"ROW({self.int_(d)}, {self.int_(d)})",
                lambda s, t: (
                    f"{self.pick(*OPS)} (SELECT {self.int_(d)}, {self.int_(d)} FROM {t} {s} WHERE {self.bool_(d)} LIMIT 1)"
                ),
            ),
            lambda: f"{self.pair(d)} {self.pick(*OPS)} {self.pair(d)}",
            lambda: f"{self.row(d)} {self.pick(*OPS)} {self.pair(d)}",
            lambda: (
                f"{self.int_(d)} {self.pick('', 'NOT ')}BETWEEN {self.pick('', 'SYMMETRIC ')}{self.int_(d)} AND {self.int_(d)}"
            ),
            lambda: (
                f"{self.row(d)} {self.pick('', 'NOT ')}BETWEEN {self.pick('', 'SYMMETRIC ')}{self.row(d)} AND {self.row(d)}"
            ),
            lambda: f"NOT ({self.bool_(d)})",
            lambda: f"({self.bool_(d)} {self.pick('AND', 'OR')} {self.bool_(d)})",
            lambda: self.sub(
                lambda s, t: (
                    f"{self.pick('', 'NOT ')}EXISTS (SELECT 1 FROM {t} {s} WHERE {self.bool_(d)})"
                )
            ),
            lambda: (
                f"CASE WHEN {self.bool_(d)} THEN {self.bool_(d)} ELSE {self.bool_(d)} END"
            ),
            lambda: f"COALESCE({self.bool_(d)}, {self.bool_(d)})",
            lambda: (
                f"({self.bool_(d)}) IS {self.pick('', 'NOT ')}{self.pick('TRUE', 'FALSE', 'UNKNOWN')}"
            ),
            lambda: f"CASE {self.row(d)} WHEN {self.row(d)} THEN {self.bool_(d)} END",
            lambda: (
                f"NULLIF({self.row(d)}, {self.row(d)}) IS {self.pick('', 'NOT ')}NULL"
            ),
            lambda: f"({self.row(d)}::pair).{self.pick('a', 'b')} IS NULL",
            lambda: (
                f"{self.pick(*[a for a, _ in self.scope] or ['ROW(1)'])} IS {self.pick('', 'NOT ')}NULL"
            ),
        ]
        if rows:
            nodes += nodes[-12:] + [nodes[8], nodes[9], nodes[16], nodes[18]] * 2
        return self.pick(*nodes)()

    def query(self) -> str:
        frm = self.pick(
            "t1",
            "t1",
            "t1 LEFT JOIN t2 ON {on}",
            "t1 JOIN t2 ON {on}",
            "t1 FULL JOIN t2 ON t1.id = t2.id",
            "t1 RIGHT JOIN t2 ON {on}",
            "t1, t2",
            "t1 LEFT JOIN td ON {on}",
            "t2",
        )
        tables = [t for t in ("t1", "t2", "td") if t in frm.split()]
        self.scope = [(t, t) for t in tables]
        if "{on}" in frm:
            frm = frm.format(on=self.bool_(1))
        depth = self.r.choice([1, 2, 2, 3])
        cols = []
        for i in range(self.r.randint(1, 4)):
            kind = self.pick(
                self.int_, self.text, self.bool_, self.bool_, self.pair, self.int_
            )
            cols.append(f"{kind(depth)} AS c{i}")
        where = f" WHERE {self.bool_(depth)}" if self.chance(0.6) else ""
        return f"SELECT {', '.join(cols)} FROM {frm}{where}"

    # general queries: CTEs, derived tables, set operations, aggregates, windows, LATERAL

    KINDS: ClassVar[dict[str, str]] = {
        "int": "int_",
        "text": "text",
        "bool": "bool_",
        "pair": "pair",
    }

    def select(
        self, tables: list[str], n: int, depth: int, where: float = 0.5
    ) -> tuple[str, list[str]]:
        """SELECT of n columns over `tables`; returns the SQL and the column kinds"""
        saved = self.scope
        self.scope = [(t, t) for t in tables]
        kinds = [self.pick("int", "int", "text", "bool", "pair") for _ in range(n)]
        cols = ", ".join(
            f"{getattr(self, self.KINDS[k])(depth)} AS c{i}"
            for i, k in enumerate(kinds)
        )
        frm = (
            ", ".join(tables)
            if len(tables) < 2 or self.chance(0.3)
            else f"{tables[0]} LEFT JOIN {tables[1]} ON {tables[0]}.id = {tables[1]}.id"
        )
        w = f" WHERE {self.bool_(depth)}" if self.chance(where) else ""
        self.scope = saved
        return f"SELECT {cols} FROM {frm}{w}", kinds

    def derived(self, alias: str, kinds: list[str]):
        self.cols[alias] = {}
        for i, k in enumerate(kinds):
            self.cols[alias].setdefault(k, []).append(f"c{i}")

    def outer_cols(self, depth: int) -> str:
        n = self.r.randint(1, 3)
        return ", ".join(
            f"{getattr(self, self.KINDS[self.pick('int', 'text', 'bool', 'pair')])(depth)} AS o{i}"
            for i in range(n)
        )

    def general(self) -> str:
        d = self.r.choice([1, 1, 2])
        shape = self.pick(
            "cte",
            "derived",
            "setop",
            "group",
            "aggregate",
            "window",
            "lateral",
            "distinct",
            "view",
            "limit",
        )
        if shape in ("cte", "derived"):
            inner, kinds = self.select(
                self.pick(["t1"], ["t2"], ["t1", "t2"]), self.r.randint(1, 3), d
            )
            self.derived("s", kinds)
            self.scope = [("s", "s")]
            if self.chance(0.4):
                self.scope.append(("t2", "t2"))
                frm = (
                    "s LEFT JOIN t2 ON s.c0 IS NOT DISTINCT FROM t2.id"
                    if kinds[0] == "int"
                    else "s, t2"
                )
            else:
                frm = "s"
            body = f"SELECT {self.outer_cols(d)} FROM {frm}" + (
                f" WHERE {self.bool_(d)}" if self.chance(0.5) else ""
            )
            return (
                f"WITH s AS ({inner}) {body}"
                if shape == "cte"
                else body.replace(f"FROM {frm}", f"FROM ({inner}) s" + frm[1:], 1)
            )
        if shape == "setop":
            n = self.r.randint(1, 3)
            self.scope = [("t1", "t1")]
            kinds = [self.pick("int", "text", "bool") for _ in range(n)]
            left = ", ".join(
                f"{getattr(self, self.KINDS[k])(d)} AS c{i}"
                for i, k in enumerate(kinds)
            )
            self.scope = [("t2", "t2")]
            right = ", ".join(getattr(self, self.KINDS[k])(d) for k in kinds)
            op = self.pick("UNION", "UNION ALL", "INTERSECT", "EXCEPT")
            return f"SELECT {left} FROM t1 {op} SELECT {right} FROM t2"
        if shape == "group":
            self.scope = [("t1", "t1")]
            key = self.pick("t1.a", "t1.b", "t1.c", "(t1.p).a")
            having = f" HAVING count(*) > {self.pick(0, 1)}" if self.chance(0.4) else ""
            return (
                f"SELECT {key} AS c0, count(*) AS c1, max(t1.b) AS c2, sum(t1.a) AS c3, count(t1.c) AS c4, "
                f"bool_and({self.bool_(d)}) AS c5 FROM t1 GROUP BY {key}{having}"
            )
        if shape == "aggregate":
            self.scope = [("t1", "t1")]
            w = f" WHERE {self.bool_(d)}" if self.chance(0.6) else ""
            return f"SELECT max(t1.a) AS c0, count(*) AS c1, min({self.int_(d)}) AS c2, array_agg(t1.b) AS c3 FROM t1{w}"
        if shape == "window":
            self.scope = [("t1", "t1")]
            return (
                f"SELECT {self.int_(d)} AS c0, row_number() OVER (ORDER BY t1.id) AS c1, "
                f"sum(t1.b) OVER (PARTITION BY t1.a) AS c2, lag(t1.a) OVER (ORDER BY t1.id) AS c3 FROM t1"
            )
        if shape == "lateral":
            self.scope = [("t1", "t1"), ("l2", "t2")]
            inner = self.int_(d)
            self.derived("l", ["int"])
            self.scope = [("t1", "t1"), ("l", "l")]
            join = self.pick(", LATERAL", " LEFT JOIN LATERAL")
            on = " ON true" if "LEFT" in join else ""
            return f"SELECT {self.outer_cols(d)} FROM t1{join} (SELECT {inner} AS c0 FROM t2 l2 WHERE l2.id = t1.id) l{on}"
        if shape == "distinct":
            q, _ = self.select(["t1"], self.r.randint(1, 3), d)
            return q.replace("SELECT", "SELECT DISTINCT", 1)
        if shape == "view":
            self.cols["v1"] = {"int": ["id", "a"], "text": ["c"]}
            self.scope = [("v1", "v1")]
            w = f" WHERE {self.bool_(d)}" if self.chance(0.6) else ""
            return f"SELECT {self.outer_cols(d)} FROM v1{w}"
        q, _ = self.select(["t1"], self.r.randint(1, 3), d)
        return f"{q} ORDER BY 1 LIMIT {self.pick(1, 2)}"
