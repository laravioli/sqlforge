"""Queries reusing a pool of expressions across a scope (the notebook)."""

from __future__ import annotations

import random

PATH = ("pz", "public")


def generate(seed: int, n: int) -> list[str]:
    gen = Gen2(random.Random(f"notebook:{seed}"))
    return [gen.query() for _ in range(n)]


OPS = ["=", "<>", "<", "<=", ">", ">="]
SWAP = {"=": "=", "<>": "<>", "<": ">", "<=": ">=", ">": "<", ">=": "<="}

INT_COLS = {
    "t1": ["id", "a", "b", "(t1.p).a", "(t1.q).b"],
    "t2": ["id", "a", "b", "n", "(t2.p).b", "((t2.x).z).a"],
    "td": ["id", "a", "b"],
    "s": ["c0", "c1"],
}
TEXT_COLS = {"t1": ["c", "d"], "t2": ["c", "(t2.x).y"], "td": [], "s": ["c2"]}


class Gen2:
    def __init__(self, rng: random.Random):
        self.r = rng
        self.tables: list[str] = []
        self.n = 0

    def pick[T](self, *o: T) -> T:
        return self.r.choice(o)

    def chance(self, p: float) -> bool:
        return self.r.random() < p

    # leaves ----------------------------------------------------------------------------------
    def int_col(self, tables: list[str] | None = None) -> str:
        tables = tables or self.tables
        opts = []
        for t in tables:
            for c in INT_COLS[t]:
                opts.append(c if c.startswith("(") else f"{t}.{c}")
        return self.r.choice(opts) if opts else "1"

    def text_col(self, tables: list[str] | None = None) -> str:
        tables = tables or self.tables
        opts = [
            c if c.startswith("(") else f"{t}.{c}" for t in tables for c in TEXT_COLS[t]
        ]
        return self.r.choice(opts) if opts else "'a'"

    def make_pool(self):
        ints = []
        for _ in range(self.r.randint(2, 4)):
            ints.append(
                self.pick(
                    self.int_col(),
                    self.int_col(),
                    self.int_col(),
                    "1",
                    "0",
                    "NULL::int",
                    f"({self.int_col()} + {self.pick('1', self.int_col())})",
                    f"COALESCE({self.int_col()}, 0)",
                    f"NULLIF({self.int_col()}, 1)",
                    f"{self.int_col()}::bigint",
                )
            )
        self.pool = ints
        self.tpool = [
            self.pick(
                self.text_col(),
                self.text_col(),
                "'a'",
                "NULL::text",
                f"({self.text_col()} || 'x')",
            )
            for _ in range(2)
        ]
        bools = ["t1.bo"] if "t1" in self.tables else []
        self.bpool = bools + [f"({self.p()} {self.pick(*OPS)} {self.p()})"]

    def p(self):
        return self.r.choice(self.pool)

    def tp(self):
        return self.r.choice(self.tpool)

    def cmp(self):
        x, y, op = self.p(), self.p(), self.pick(*OPS)
        if self.chance(0.3):
            x, y, op = y, x, SWAP[op]
        return f"{x} {op} {y}"

    # conditions ------------------------------------------------------------------------------
    def bool_(self, d: int) -> str:
        leaves = [
            lambda: self.r.choice(self.bpool),
            lambda: self.cmp(),
            lambda: self.cmp(),
            lambda: f"{self.p()} IS {self.pick('', 'NOT ')}NULL",
            lambda: self.pick("true", "false", "NULL::bool"),
        ]
        if d <= 0:
            return self.pick(*leaves)()
        d -= 1
        arr_items = lambda: ", ".join(
            self.pick(self.p(), self.p(), "NULL::int", "1")
            for _ in range(self.r.randint(1, 3))
        )
        nodes = leaves + [
            lambda: f"({self.bool_(d)} {self.pick('AND', 'OR')} {self.bool_(d)})",
            lambda: f"({self.bool_(d)} {self.pick('AND', 'OR')} {self.bool_(d)})",
            lambda: f"NOT ({self.bool_(d)})",
            lambda: f"{self.p()} IS {self.pick('', 'NOT ')}DISTINCT FROM {self.p()}",
            lambda: f"{self.p()} {self.pick('IN', 'NOT IN')} ({arr_items()})",
            lambda: (
                f"{self.p()} {self.pick('', 'NOT ')}BETWEEN {self.pick('', 'SYMMETRIC ')}{self.p()} AND {self.p()}"
            ),
            lambda: (
                f"{self.p()} {self.pick(*OPS)} {self.pick('ANY', 'ALL', 'SOME')} (ARRAY[{arr_items()}])"
            ),
            lambda: (
                f"{self.p()} {self.pick('=', '<>', '<')} {self.pick('ANY', 'ALL')} ({self.pick('t1.arr' if 't1' in self.tables else 'ARRAY[1]', chr(39) + '{}' + chr(39) + '::int[]', 'NULL::int[]', 'ARRAY[NULL::int]')})"
            ),
            lambda: self.subq_pred(d),
            lambda: self.subq_pred(d),
            lambda: (
                f"{self.pick('', 'NOT ')}EXISTS (SELECT 1 FROM t2 s{self.next()} WHERE {self.corr(d)})"
            ),
            lambda: (
                f"{self.tp()} {self.pick('LIKE', 'NOT LIKE', 'ILIKE', '~', '!~', 'SIMILAR TO')} {self.pick(repr('a%'), repr('%'), self.tp())}"
            ),
            lambda: f"{self.tp()} {self.pick('=', '<>', '<', '>=')} {self.tp()}",
            lambda: (
                f"({self.bool_(d)}) IS {self.pick('', 'NOT ')}{self.pick('TRUE', 'FALSE', 'UNKNOWN')}"
            ),
            lambda: f"COALESCE({self.bool_(d)}, {self.bool_(d)})",
            lambda: (
                f"CASE WHEN {self.bool_(d)} THEN {self.bool_(d)} {self.pick('', 'ELSE ' + self.bool_(d))} END"
            ),
            lambda: (
                f"({self.cmp()}) {self.pick('=', '<>', 'IS DISTINCT FROM', 'IS NOT DISTINCT FROM')} ({self.cmp()})"
            ),
            lambda: self.rowpred(d),
            lambda: (
                f"{self.pick('t1.arr' if 't1' in self.tables else 'ARRAY[1]')} {self.pick('@>', '<@', '&&')} ARRAY[{self.p()}]"
            ),
            lambda: f"({self.arr()}) IS {self.pick('', 'NOT ')}NULL",
        ]
        return self.pick(*nodes)()

    def next(self):
        self.n += 1
        return self.n

    def corr(self, d: int) -> str:
        """a condition inside a subquery over `t2 s{n}` correlated with the outer pool"""
        s = f"s{self.n}"
        return self.pick(
            f"{s}.a = {self.p()}",
            f"{s}.a {self.pick(*OPS)} {self.p()}",
            f"{s}.c IS NOT DISTINCT FROM {self.tp()}",
            f"{s}.a IS NULL",
            f"{s}.b > {self.p()} AND {s}.a IS NOT NULL",
            "true",
        )

    def subq_pred(self, d: int) -> str:
        k = self.next()
        s = f"s{k}"
        col = self.pick(
            f"{s}.a", f"{s}.b", f"{s}.n", f"COALESCE({s}.a, 0)", f"NULLIF({s}.b, 1)"
        )
        where = self.pick(
            "",
            f" WHERE {s}.a IS NOT NULL",
            f" WHERE {s}.a = {self.p()}",
            f" WHERE {s}.b > 1",
            " WHERE false",
        )
        sub = f"(SELECT {col} FROM t2 {s}{where})"
        kind = self.pick("in", "in", "any", "all")
        if kind == "in":
            return f"{self.p()} {self.pick('IN', 'NOT IN')} {sub}"
        return f"{self.p()} {self.pick(*OPS)} {kind.upper()} {sub}"

    def arr(self):
        a = "t1.arr" if "t1" in self.tables else "ARRAY[1]"
        return self.pick(
            f"{a} || {a}",
            f"{a} || {self.p()}",
            f"{self.p()} || {a}",
            f"{a} || NULL::int",
            f"NULL::int[] || {a}",
            f"{a} || NULL::int[]",
            "NULL::int[] || NULL::int",
        )

    def rowpred(self, d: int) -> str:
        tabs = [t for t in self.tables if t in ("t1", "t2", "td")]
        opts = [
            lambda: (
                f"ROW({self.p()}, {self.p()}) {self.pick(*OPS)} ROW({self.p()}, {self.p()})"
            ),
            lambda: (
                f"({self.p()}, {self.p()}) {self.pick('IN', 'NOT IN')} (({self.p()}, {self.p()}), ({self.p()}, {self.p()}))"
            ),
            lambda: f"ROW({self.p()}, {self.p()}) IS {self.pick('', 'NOT ')}NULL",
            lambda: (
                f"ROW({self.p()}, {self.p()}) IS {self.pick('', 'NOT ')}DISTINCT FROM ROW({self.p()}, {self.p()})"
            ),
        ]
        if tabs:
            t = self.r.choice(tabs)
            opts += [
                lambda: f"{t} IS {self.pick('', 'NOT ')}NULL",
                lambda: f"{t} IS {self.pick('', 'NOT ')}NULL",
                lambda: f"{t} IS {self.pick('', 'NOT ')}DISTINCT FROM {t}",
                lambda: f"{t} {self.pick('=', '<>', '<')} {t}",
                lambda: f"NOT ({t} IS NOT NULL)",
            ]
        if "t1" in self.tables:
            opts += [
                lambda: f"t1.p IS {self.pick('', 'NOT ')}NULL",
                lambda: f"t1.p {self.pick('=', '<>', '<', 'IS DISTINCT FROM')} t1.q",
                lambda: f"(t1.p).a {self.pick(*OPS)} (t1.q).a",
                lambda: f"t1.p IN (t1.q, ROW({self.p()}, {self.p()})::pair)",
            ]
        if "t2" in self.tables:
            opts += [
                lambda: f"t2.x IS {self.pick('', 'NOT ')}NULL",
                lambda: f"(t2.x).z IS {self.pick('', 'NOT ')}NULL",
            ]
        return self.pick(*opts)()

    # values ----------------------------------------------------------------------------------
    def int_(self, d: int) -> str:
        leaves = [
            lambda: self.p(),
            lambda: self.p(),
            lambda: self.pick("0", "1", "NULL::int"),
        ]
        if d <= 0:
            return self.pick(*leaves)()
        d -= 1
        nodes = leaves + [
            lambda: self.case_chain(),
            lambda: self.case_chain(),
            lambda: (
                f"CASE WHEN {self.bool_(d)} THEN {self.int_(d)} {self.pick('', 'ELSE ' + self.int_(d))} END"
            ),
            lambda: (
                f"CASE {self.p()} WHEN {self.p()} THEN {self.int_(d)} WHEN {self.p()} THEN {self.int_(d)} {self.pick('', 'ELSE ' + self.int_(d))} END"
            ),
            lambda: f"COALESCE({self.int_(d)}, {self.int_(d)})",
            lambda: f"NULLIF({self.int_(d)}, {self.int_(d)})",
            lambda: f"{self.pick('GREATEST', 'LEAST')}({self.int_(d)}, {self.int_(d)})",
            lambda: f"({self.int_(d)} {self.pick('+', '-', '*')} {self.int_(d)})",
            lambda: self.scalar_sub(),
            lambda: f"array_length({self.arr()}, 1)",
            lambda: f"cardinality({self.arr()})",
        ]
        return self.pick(*nodes)()

    def scalar_sub(self):
        k = self.next()
        s = f"s{k}"
        agg = self.chance(0.3)
        col = (
            self.pick("count(*)", f"max({s}.a)", f"count({s}.a)")
            if agg
            else self.pick(f"{s}.a", f"{s}.b", f"{s}.n")
        )
        where = self.pick(
            f"{s}.a = {self.p()}", f"{s}.b > 1", "true", f"{s}.a IS NOT NULL"
        )
        lim = "" if agg else " LIMIT 1"
        return f"(SELECT {col} FROM t2 {s} WHERE {where}{lim})"

    def case_chain(self):
        x, y = self.p(), self.p()
        arms = []
        for i in range(self.r.randint(2, 3)):
            op = self.pick(*OPS)
            a, b = (x, y) if self.chance(0.6) else (y, x)
            arms.append(f"WHEN {a} {op} {b} THEN {i + 1}")
        return f"CASE {' '.join(arms)} END"

    def text_(self, d: int) -> str:
        if d <= 0:
            return self.tp()
        d -= 1
        return self.pick(
            self.tp(),
            f"({self.tp()} || {self.tp()})",
            f"COALESCE({self.tp()}, {self.tp()})",
            f"CASE WHEN {self.bool_(d)} THEN {self.tp()} END",
            f"{self.p()}::text",
            f"({self.p()} || 'x')",
        )

    # queries ---------------------------------------------------------------------------------
    def on(self, left: list[str], right: str):
        saved = self.tables
        self.tables = left + [right]
        c = self.pick(
            f"{self.int_col(left)} = {self.int_col([right])}",
            f"{self.int_col(left)} = {self.int_col([right])} AND {self.bool_(1)}",
            self.bool_(1),
            f"{self.int_col(left)} IS NULL",
            f"{self.int_col([right])} {self.pick(*OPS)} {self.int_col(left)}",
            f"{self.cmp()}",
        )
        self.tables = saved
        return c

    def query(self) -> str:
        shape = self.pick(
            "t1",
            "t2",
            "left",
            "left",
            "right",
            "inner",
            "full",
            "chain",
            "comma",
            "derived",
            "derived",
        )
        if shape in ("t1", "t2"):
            self.tables = [shape]
            self.make_pool()
            frm = shape
        elif shape == "comma":
            self.tables = ["t1", "t2"]
            self.make_pool()
            frm = "t1, t2"
        elif shape == "derived":
            self.tables = ["t1"]
            inner_pool_tabs = ["t2"]
            saved = self.tables
            self.tables = inner_pool_tabs
            self.make_pool()
            inner = (
                f"SELECT {self.int_(1)} AS c0, {self.p()} AS c1, {self.text_(1)} AS c2 FROM t2"
                + (f" WHERE {self.bool_(1)}" if self.chance(0.5) else "")
            )
            self.tables = saved
            join = self.pick("LEFT JOIN", "JOIN", "RIGHT JOIN")
            self.tables = ["t1", "s"]
            self.make_pool()
            on = self.pick(
                "t1.a = s.c0",
                "t1.id = s.c1",
                "s.c0 IS NOT NULL",
                "true",
                f"{self.cmp()}",
            )
            frm = f"t1 {join} ({inner}) s ON {on}"
        else:
            self.tables = ["t1", "t2"] + (["td"] if shape == "chain" else [])
            self.make_pool()
            if shape == "full":
                frm = f"t1 FULL JOIN t2 ON {self.pick('t1.id = t2.id', 't1.a = t2.a', 't1.b = t2.b AND t1.a = t2.a')}"
            elif shape == "chain":
                frm = f"t1 LEFT JOIN t2 ON {self.on(['t1'], 't2')} {self.pick('LEFT', 'INNER', 'RIGHT')} JOIN td ON {self.on(['t1', 't2'], 'td')}"
            else:
                kw = {"left": "LEFT JOIN", "right": "RIGHT JOIN", "inner": "JOIN"}[
                    shape
                ]
                frm = f"t1 {kw} t2 ON {self.on(['t1'], 't2')}"
        depth = self.pick(1, 2, 2, 3)
        cols = []
        for i in range(self.r.randint(1, 4)):
            kind = self.pick(
                "pool", "pool", "int", "int", "bool", "bool", "text", "row"
            )
            if kind == "pool":
                v = self.p()
            elif kind == "int":
                v = self.int_(depth)
            elif kind == "bool":
                v = self.bool_(depth)
            elif kind == "text":
                v = self.text_(depth)
            else:
                v = self.rowpred(depth)
            cols.append(f"{v} AS c{i}")
        where = f" WHERE {self.bool_(depth)}" if self.chance(0.7) else ""
        return f"SELECT {', '.join(cols)} FROM {frm}{where}"
