"""Type-aware queries over cmp with the patterns of the simplification rules."""

from __future__ import annotations

import random
from dataclasses import dataclass

PATH = ("cmp", "public")
PATTERN_RATE = 0.3
INTS = [-1, 0, 1, 2, 3, 5, 10]
TEXTS = ["a", "B", "b", "A", "ab", ""]
DATES = ["2020-01-01", "2020-01-15", "2020-02-01", "2021-06-30"]
INT, BOOL, TEXT, DATE = "int", "bool", "text", "date"


def generate(seed: int, n: int) -> list[str]:
    gen = Gen(random.Random(f"rules:{seed}"), PATTERN_RATE)
    return [gen.query() for _ in range(n)]


TABLE_COLS = [
    ("id", INT), ("k", INT), ("i1", INT), ("i2", INT), ("b1", BOOL),
    ("b2", BOOL), ("s1", TEXT), ("s2", TEXT), ("d1", DATE), ("d2", DATE),
]  # fmt: skip
VIEW_COLS = {
    "v_left": [("id", INT), ("r_i1", INT), ("r_b1", BOOL), ("r_s1", TEXT), ("taut", BOOL), ("contra", BOOL), ("case_taut", TEXT)],
    "v_agg": [("m", INT), ("ms", TEXT), ("n", INT), ("ba", BOOL)],
    "v_plain": [("id", INT), ("i1", INT), ("i2", INT), ("s1", TEXT), ("s2", TEXT), ("b1", BOOL), ("b2", BOOL),
                ("i1p", INT), ("i2c", INT), ("cat", TEXT), ("btw", BOOL)],
}  # fmt: skip
NULLS = {
    INT: "NULL::int",
    BOOL: "NULL::boolean",
    TEXT: "NULL::text",
    DATE: "NULL::date",
}
CMP = ["=", "<>", "<", "<=", ">", ">="]


@dataclass
class Source:
    alias: str
    cols: list[tuple[str, str]]


@dataclass
class Ctx:
    sources: list[Source]
    outer: list[Source]


def par(s: str) -> str:
    return s if _atomic(s) else f"({s})"


def _atomic(s: str) -> bool:
    s = s.strip()
    if s.startswith("(") and s.endswith(")"):
        depth = 0
        for i, ch in enumerate(s):
            depth += ch == "("
            depth -= ch == ")"
            if depth == 0 and i != len(s) - 1:
                return False
        return True
    import re

    return bool(re.fullmatch(r"[\w.]+|'[^']*'|NULL::\w+|DATE '[^']*'", s))


class Gen:
    def __init__(self, rng: random.Random, pattern_rate: float):
        self.r = rng
        self.n = 0
        self.pattern_rate = pattern_rate
        self.ctes: list[tuple[str, list[tuple[str, str]]]] = []

    def fresh(self, p: str = "a") -> str:
        self.n += 1
        return f"{p}{self.n}"

    # ------------------------------------------------------------------ atoms
    def col(self, ctx: Ctx, typ: str) -> str | None:
        pools = [ctx.sources]
        if ctx.outer and self.r.random() < 0.25:
            pools.insert(0, ctx.outer)
        for pool in pools:
            cands = [(s.alias, c) for s in pool for c, t in s.cols if t == typ]
            if cands:
                a, c = self.r.choice(cands)
                return f"{a}.{c}"
        return None

    def lit(self, typ: str) -> str:
        r = self.r
        if typ == INT:
            v = r.choice(INTS)
            return str(v) if v >= 0 else f"({v})"
        if typ == BOOL:
            return r.choice(["TRUE", "FALSE"])
        if typ == TEXT:
            return "'" + r.choice(TEXTS) + "'"
        return f"DATE '{r.choice(DATES)}'"

    def atom(self, ctx: Ctx, typ: str) -> str:
        x = self.r.random()
        if x < 0.78:
            c = self.col(ctx, typ)
            if c:
                return c
        if x < 0.95:
            return self.lit(typ)
        return NULLS[typ]

    # ------------------------------------------------------------------ expressions
    def expr(self, ctx: Ctx, typ: str, d: int) -> str:
        if d <= 0 or self.r.random() < 0.25:
            return self.atom(ctx, typ)
        return {INT: self.int_, BOOL: self.bool_, TEXT: self.text_, DATE: self.date_}[
            typ
        ](ctx, d)

    def common(self, ctx: Ctx, typ: str, d: int) -> str:
        r = self.r
        k = r.choice(["coalesce", "nullif", "case", "case_simple", "greatest"])
        e = lambda: self.expr(ctx, typ, d - 1)
        if k == "coalesce":
            return f"COALESCE({', '.join(e() for _ in range(r.choice([2, 2, 3])))})"
        if k == "nullif":
            return f"NULLIF({e()}, {e()})"
        if k == "greatest":
            return f"{r.choice(['GREATEST', 'LEAST'])}({e()}, {e()})"
        if k == "case_simple":
            st = r.choice([INT, TEXT])
            arms = " ".join(
                f"WHEN {self.lit(st)} THEN {e()}" for _ in range(r.choice([1, 2]))
            )
            other = f" ELSE {e()}" if r.random() < 0.6 else ""
            return f"CASE {par(self.expr(ctx, st, d - 1))} {arms}{other} END"
        arms = " ".join(
            f"WHEN {self.bool_(ctx, d - 1)} THEN {e()}"
            for _ in range(r.choice([1, 1, 2]))
        )
        other = f" ELSE {e()}" if r.random() < 0.6 else ""
        return f"CASE {arms}{other} END"

    def scalar_sub(self, ctx: Ctx, typ: str, d: int) -> str:
        r = self.r
        t = r.choice(["t1", "t2", "t3"])
        z = self.fresh("z")
        inner = Ctx([Source(z, TABLE_COLS)], ctx.sources + ctx.outer)
        where = f" WHERE {self.bool_(inner, max(d - 1, 1))}" if r.random() < 0.8 else ""
        if typ == BOOL:
            agg = r.choice([f"bool_or({z}.b1)", f"bool_and({z}.b2)"])
            return f"(SELECT {agg} FROM {t} AS {z}{where})"
        col = r.choice([c for c, ct in TABLE_COLS if ct == typ])
        if r.random() < 0.5:
            fn = (
                "count(*)"
                if typ == INT and r.random() < 0.3
                else f"{r.choice(['max', 'min'])}({z}.{col})"
            )
            return f"(SELECT {fn} FROM {t} AS {z}{where})"
        return f"(SELECT {z}.{col} FROM {t} AS {z}{where} ORDER BY {z}.id LIMIT 1)"

    def int_(self, ctx: Ctx, d: int) -> str:
        r = self.r
        k = r.choices(
            ["arith", "neg", "const", "common", "sub", "func", "len"],
            weights=[30, 5, 5, 35, 10, 8, 7],
        )[0]
        if k == "arith":
            return f"{par(self.expr(ctx, INT, d - 1))} {r.choice(['+', '-', '*'])} {par(self.expr(ctx, INT, d - 1))}"
        if k == "neg":
            return f"-{par(self.expr(ctx, INT, d - 1))}"
        if k == "const":
            return f"({self.lit(INT)} {r.choice(['+', '*'])} {self.lit(INT)})"
        if k == "sub":
            return self.scalar_sub(ctx, INT, d)
        if k == "func":
            return f"abs({self.expr(ctx, INT, d - 1)})"
        if k == "len":
            return f"length({self.expr(ctx, TEXT, d - 1)})"
        return self.common(ctx, INT, d)

    def text_(self, ctx: Ctx, d: int) -> str:
        r = self.r
        k = r.choices(
            ["pipe", "concat", "common", "upper", "sub", "const"],
            weights=[30, 12, 35, 8, 8, 7],
        )[0]
        if k == "pipe":
            return f"{par(self.expr(ctx, TEXT, d - 1))} || {par(self.expr(ctx, TEXT, d - 1))}"
        if k == "concat":
            return (
                f"CONCAT({self.expr(ctx, TEXT, d - 1)}, {self.expr(ctx, TEXT, d - 1)})"
            )
        if k == "upper":
            return f"{r.choice(['upper', 'lower'])}({self.expr(ctx, TEXT, d - 1)})"
        if k == "sub":
            return self.scalar_sub(ctx, TEXT, d)
        if k == "const":
            return r.choice(
                [
                    f"CONCAT({self.lit(TEXT)}, {self.lit(TEXT)})",
                    f"{self.lit(TEXT)} || {self.lit(TEXT)}",
                ]
            )
        return self.common(ctx, TEXT, d)

    def date_(self, ctx: Ctx, d: int) -> str:
        r = self.r
        k = r.choices(
            ["plus", "trunc", "trunc_const", "common", "sub"],
            weights=[25, 10, 5, 50, 10],
        )[0]
        if k == "plus":
            return f"{par(self.expr(ctx, DATE, d - 1))} + {par(self.expr(ctx, INT, d - 1))}"
        if k == "trunc":
            return f"date_trunc('month', {self.expr(ctx, DATE, d - 1)})::date"
        if k == "trunc_const":
            return f"date_trunc('month', {self.lit(DATE)})::date"
        if k == "sub":
            return self.scalar_sub(ctx, DATE, d)
        return self.common(ctx, DATE, d)

    def cmp_operands(self, ctx: Ctx, d: int):
        typ = self.r.choices([INT, TEXT, DATE, BOOL], weights=[50, 25, 20, 5])[0]
        left = self.expr(ctx, typ, d - 1)
        right = self.lit(typ) if self.r.random() < 0.6 else self.expr(ctx, typ, d - 1)
        return typ, left, right

    def bool_(self, ctx: Ctx, d: int) -> str:
        r = self.r
        if d <= 0:
            return self.small_bool(ctx)
        if r.random() < self.pattern_rate:
            return self.pattern(ctx, d)
        k = r.choices(
            ["col", "cmp", "and", "or", "not", "isnull", "istrue", "distinct", "between", "in",
             "exists", "common", "like", "in_sub"],
            weights=[8, 25, 12, 10, 5, 8, 4, 4, 5, 4, 4, 5, 3, 3],
        )[0]  # fmt: skip
        if k == "col":
            return self.atom(ctx, BOOL)
        if k == "cmp":
            _, a, b = self.cmp_operands(ctx, d)
            return f"{par(a)} {r.choice(CMP)} {par(b)}"
        if k in ("and", "or"):
            return f"{par(self.bool_(ctx, d - 1))} {k.upper()} {par(self.bool_(ctx, d - 1))}"
        if k == "not":
            return f"NOT {par(self.bool_(ctx, d - 1))}"
        if k == "isnull":
            typ = r.choice([INT, TEXT, DATE, BOOL])
            return f"{par(self.expr(ctx, typ, d - 1))} IS {r.choice(['', 'NOT '])}NULL"
        if k == "istrue":
            return f"{par(self.bool_(ctx, d - 1))} IS {r.choice(['', 'NOT '])}{r.choice(['TRUE', 'FALSE'])}"
        if k == "distinct":
            typ, a, b = self.cmp_operands(ctx, d)
            return f"{par(a)} IS {r.choice(['', 'NOT '])}DISTINCT FROM {par(b)}"
        if k == "between":
            typ = r.choice([INT, INT, DATE, TEXT])
            sym = r.choice(["", "", "SYMMETRIC "])
            neg = r.choice(["", "", "NOT "])
            return f"{par(self.expr(ctx, typ, d - 1))} {neg}BETWEEN {sym}{par(self.expr(ctx, typ, 0))} AND {par(self.expr(ctx, typ, 0))}"
        if k == "in":
            typ = r.choice([INT, TEXT])
            items = ", ".join(self.lit(typ) for _ in range(r.choice([1, 2, 3])))
            return f"{par(self.expr(ctx, typ, d - 1))} {r.choice(['', 'NOT '])}IN ({items})"
        if k == "in_sub":
            z = self.fresh("z")
            inner = Ctx([Source(z, TABLE_COLS)], ctx.sources + ctx.outer)
            return f"{par(self.expr(ctx, INT, d - 1))} {r.choice(['', 'NOT '])}IN (SELECT {z}.{r.choice(['i1', 'i2'])} FROM {r.choice(['t1', 't2', 't3'])} AS {z} WHERE {self.bool_(inner, 1)})"
        if k == "exists":
            z = self.fresh("z")
            inner = Ctx([Source(z, TABLE_COLS)], ctx.sources + ctx.outer)
            return f"{r.choice(['', 'NOT '])}EXISTS (SELECT 1 FROM {r.choice(['t1', 't2', 't3'])} AS {z} WHERE {self.bool_(inner, max(d - 1, 1))})"
        if k == "like":
            return f"{par(self.expr(ctx, TEXT, d - 1))} {r.choice(['', 'NOT '])}LIKE {r.choice(['a%', '%b', 'A%'])!r}"
        return self.common(ctx, BOOL, d)

    def small_bool(self, ctx: Ctx) -> str:
        r = self.r
        x = r.random()
        if x < 0.5:
            c = self.col(ctx, BOOL)
            if c:
                return c
        if x < 0.85:
            typ = r.choices([INT, TEXT, DATE], weights=[60, 25, 15])[0]
            c = self.col(ctx, typ) or self.lit(typ)
            return f"{c} {r.choice(CMP)} {self.lit(typ)}"
        if x < 0.93:
            c = self.col(ctx, TEXT) or self.lit(TEXT)
            return f"{c} LIKE {r.choice(['a%', '%b'])!r}"
        typ = r.choice([INT, TEXT, BOOL])
        return f"{self.col(ctx, typ) or self.lit(typ)} IS {r.choice(['', 'NOT '])}NULL"

    def pattern(self, ctx: Ctx, d: int) -> str:
        """shapes an optimizer's simplify rewrites"""
        r = self.r
        P = lambda: self.small_bool(ctx)
        Q = lambda: self.bool_(ctx, max(d - 1, 0))
        k = r.choice(
            ["compl_or", "compl_and", "absorb_and", "absorb_or", "absorb_plain", "elim_or", "elim_and",
             "contra", "merge", "between_sym", "const_cmp", "notnot", "eq_bool", "de_morgan"]
        )  # fmt: skip
        if k == "compl_or":
            p = P()
            return f"{par(p)} OR NOT {par(p)}"
        if k == "compl_and":
            p = P()
            return f"{par(p)} AND NOT {par(p)}"
        if k == "absorb_and":
            p = P()
            return f"{par(p)} AND (NOT {par(p)} OR {par(Q())})"
        if k == "absorb_or":
            p = P()
            return f"{par(p)} OR (NOT {par(p)} AND {par(Q())})"
        if k == "absorb_plain":
            p = P()
            op1, op2 = r.choice([("AND", "OR"), ("OR", "AND")])
            return f"{par(p)} {op1} ({par(p)} {op2} {par(Q())})"
        if k == "elim_or":
            p, q = P(), P()
            return f"({par(q)} AND {par(p)}) OR ({par(q)} AND NOT {par(p)})"
        if k == "elim_and":
            p, q = P(), P()
            return f"({par(q)} OR {par(p)}) AND ({par(q)} OR NOT {par(p)})"
        if k in ("contra", "merge"):
            typ = r.choices([INT, TEXT, DATE], weights=[60, 25, 15])[0]
            c = self.col(ctx, typ) or self.lit(typ)
            conn = "AND" if k == "contra" else r.choice(["AND", "OR"])
            return f"{c} {r.choice(CMP)} {self.lit(typ)} {conn} {c} {r.choice(CMP)} {self.lit(typ)}"
        if k == "between_sym":
            typ = r.choice([INT, INT, DATE, TEXT])
            c = self.col(ctx, typ) or self.lit(typ)
            extra = (
                f" AND {c} {r.choice(CMP)} {self.lit(typ)}" if r.random() < 0.7 else ""
            )
            neg = r.choice(["", "", "NOT "])
            return (
                f"{c} {neg}BETWEEN SYMMETRIC {self.lit(typ)} AND {self.lit(typ)}{extra}"
            )
        if k == "const_cmp":
            typ = r.choices([INT, TEXT, DATE], weights=[30, 50, 20])[0]
            return f"{self.lit(typ)} {r.choice(CMP)} {self.lit(typ)}"
        if k == "notnot":
            return f"NOT NOT {par(P())}"
        if k == "eq_bool":
            return f"{par(P())} {r.choice(['=', '<>'])} {r.choice(['TRUE', 'FALSE'])}"
        return f"NOT ({par(P())} {r.choice(['AND', 'OR'])} {par(Q())})"

    # ------------------------------------------------------------------ FROM
    def from_item(self, depth: int, outer: list[Source]) -> tuple[str, Source]:
        r = self.r
        alias = self.fresh()
        kinds = ["table", "view", "derived", "agg", "window", "union", "cte"]
        weights = [50, 10, 14 if depth > 0 else 0, 7, 6, 5, 12 if self.ctes else 0]
        k = r.choices(kinds, weights=weights)[0]
        if k == "table":
            return f"{r.choice(['t1', 't2', 't3'])} AS {alias}", Source(
                alias, TABLE_COLS
            )
        if k == "view":
            v = r.choice(list(VIEW_COLS))
            return f"{v} AS {alias}", Source(alias, VIEW_COLS[v])
        if k == "cte":
            name, cols = r.choice(self.ctes)
            return f"{name} AS {alias}", Source(alias, cols)
        if k == "derived":
            sql, cols = self.select_core(depth - 1, [])
            return f"({sql}) AS {alias}", Source(alias, cols)
        if k == "agg":
            z = self.fresh("z")
            inner = Ctx([Source(z, TABLE_COLS)], [])
            where = f" WHERE {self.bool_(inner, 1)}" if r.random() < 0.6 else ""
            sql = (
                f"(SELECT max({z}.i1) AS m, min({z}.s1) AS ms, count(*) AS n, bool_and({z}.b1) AS ba, "
                f"max({z}.d1) AS md, max({z}.i2) AS m2 FROM {r.choice(['t1', 't2', 't3'])} AS {z}{where}) AS {alias}"
            )
            return sql, Source(
                alias,
                [
                    ("m", INT),
                    ("ms", TEXT),
                    ("n", INT),
                    ("ba", BOOL),
                    ("md", DATE),
                    ("m2", INT),
                ],
            )
        if k == "window":
            z = self.fresh("z")
            sql = (
                f"(SELECT {z}.id AS id, {z}.i1 AS i1, lag({z}.i1) OVER (ORDER BY {z}.id) AS li, "
                f"lead({z}.b1) OVER (ORDER BY {z}.id) AS lb, first_value({z}.s1) OVER (ORDER BY {z}.id) AS fs "
                f"FROM {r.choice(['t1', 't2', 't3'])} AS {z}) AS {alias}"
            )
            return sql, Source(
                alias,
                [("id", INT), ("i1", INT), ("li", INT), ("lb", BOOL), ("fs", TEXT)],
            )
        z, q = self.fresh("z"), self.fresh("z")
        lc = [r.choice(["i1", "i2"]), r.choice(["b1", "b2"]), r.choice(["s1", "s2"])]
        rc = [r.choice(["i1", "i2"]), r.choice(["b1", "b2"]), r.choice(["s1", "s2"])]
        sql = (
            f"(SELECT {z}.{lc[0]} AS u, {z}.{lc[1]} AS v, {z}.{lc[2]} AS w FROM {r.choice(['t1', 't2'])} AS {z} "
            f"{r.choice(['UNION', 'UNION ALL', 'INTERSECT', 'EXCEPT'])} "
            f"SELECT {q}.{rc[0]}, {q}.{rc[1]}, {q}.{rc[2]} FROM {r.choice(['t2', 't3'])} AS {q}) AS {alias}"
        )
        return sql, Source(alias, [("u", INT), ("v", BOOL), ("w", TEXT)])

    def lateral(self, visible: list[Source], depth: int) -> tuple[str, Source]:
        r = self.r
        alias = self.fresh("l")
        n = r.choice([1, 2])
        types = [
            r.choices([BOOL, INT, TEXT], weights=[50, 30, 20])[0] for _ in range(n)
        ]
        if r.random() < 0.5:  # no FROM: only reads the left items
            ctx = Ctx([], visible)
            sel = ", ".join(
                f"{self.expr(ctx, t, 2)} AS c{i}" for i, t in enumerate(types)
            )
            sql = f"(SELECT {sel}) AS {alias}"
        else:
            z = self.fresh("z")
            ctx = Ctx([Source(z, TABLE_COLS)], visible)
            sel = ", ".join(
                f"{self.expr(ctx, t, 2)} AS c{i}" for i, t in enumerate(types)
            )
            sql = f"(SELECT {sel} FROM {r.choice(['t1', 't2', 't3'])} AS {z} WHERE {self.bool_(ctx, 1)} ORDER BY {z}.id LIMIT 1) AS {alias}"
        return sql, Source(alias, [(f"c{i}", t) for i, t in enumerate(types)])

    def from_(self, depth: int, outer: list[Source]) -> tuple[str, list[Source]]:
        r = self.r
        sql, src = self.from_item(depth, outer)
        sources = [src]
        group = 0  # first item of the current comma group: ON can't see further left
        for _ in range(r.choice([0, 1, 1, 1, 2, 2, 3])):
            kind = r.choices(
                [
                    "JOIN",
                    "LEFT JOIN",
                    "RIGHT JOIN",
                    "FULL JOIN",
                    "CROSS JOIN",
                    ",",
                    "LATERAL",
                ],
                weights=[18, 32, 12, 8, 6, 8, 10],
            )[0]
            if kind == "LATERAL":
                lsql, lsrc = self.lateral(sources + outer, depth)
                if r.random() < 0.5:
                    sql += f" CROSS JOIN LATERAL {lsql}"
                else:
                    sql += f" LEFT JOIN LATERAL {lsql} ON TRUE"
                sources.append(lsrc)
                continue
            isql, isrc = self.from_item(depth, outer)
            if kind == ",":
                sql += f", {isql}"
                group = len(sources)
            elif kind == "CROSS JOIN":
                sql += f" CROSS JOIN {isql}"
            else:
                visible = sources[group:] + [isrc]
                on = self.join_cond(visible, isrc, outer, full=kind == "FULL JOIN")
                sql += f" {kind} {isql} ON {on}"
            sources.append(isrc)
        return sql, sources

    def join_cond(
        self, visible: list[Source], right: Source, outer: list[Source], full: bool
    ) -> str:
        r = self.r
        left = [s for s in visible if s is not right]
        lk = self.key(left)
        rk = self.key([right])
        eq = f"{lk} = {rk}" if lk and rk else None
        if full:
            return eq or "TRUE"
        x = r.random()
        if eq and x < 0.55:
            return eq
        if eq and x < 0.8:
            return f"{eq} AND {par(self.bool_(Ctx(visible, outer), 1))}"
        return self.bool_(Ctx(visible, outer), 2)

    def key(self, sources: list[Source]) -> str | None:
        cands = [(s.alias, c) for s in sources for c, t in s.cols if t == INT]
        pref = [x for x in cands if x[1] in ("k", "id", "u", "m", "c0")]
        pick = self.r.choice(pref or cands) if cands else None
        return f"{pick[0]}.{pick[1]}" if pick else None

    # ------------------------------------------------------------------ SELECT
    def select_core(
        self, depth: int, outer: list[Source], sig: list[str] | None = None
    ):
        r = self.r
        from_sql, sources = self.from_(depth, outer)
        ctx = Ctx(sources, outer)
        types = sig or [
            r.choices([BOOL, INT, TEXT, DATE], weights=[40, 25, 20, 15])[0]
            for _ in range(r.choice([1, 2, 3, 4]))
        ]
        exprs = [self.expr(ctx, t, r.choice([1, 2, 2, 3])) for t in types]
        sel = ", ".join(f"{e} AS c{i}" for i, e in enumerate(exprs))
        where = (
            f" WHERE {self.bool_(ctx, r.choice([1, 2, 3]))}"
            if r.random() < 0.55
            else ""
        )
        return f"SELECT {sel} FROM {from_sql}{where}", [
            (f"c{i}", t) for i, t in enumerate(types)
        ]

    def aggregate_query(self):
        r = self.r
        from_sql, sources = self.from_(1, [])
        ctx = Ctx(sources, [])
        where = f" WHERE {self.bool_(ctx, 2)}" if r.random() < 0.6 else ""
        items = [
            f"max({self.expr(ctx, INT, 1)})",
            "count(*)",
            f"bool_or({self.expr(ctx, BOOL, 1)})",
            f"min({self.expr(ctx, TEXT, 1)})",
            f"count({self.expr(ctx, DATE, 1)})",
        ]
        r.shuffle(items)
        items = items[: r.choice([1, 2, 3])]
        if r.random() < 0.4:
            key = self.expr(ctx, INT, 0)
            return f"SELECT {key} AS g, {', '.join(f'{e} AS c{i}' for i, e in enumerate(items))} FROM {from_sql}{where} GROUP BY 1"
        return f"SELECT {', '.join(f'{e} AS c{i}' for i, e in enumerate(items))} FROM {from_sql}{where}"

    def query(self) -> str:
        r = self.r
        self.ctes = []
        with_sql = ""
        if r.random() < 0.2:
            parts = []
            for i in range(r.choice([1, 2])):
                sql, cols = self.select_core(1, [])
                name = f"w{i}"
                parts.append(f"{name} AS ({sql})")
                self.ctes.append((name, cols))
            with_sql = "WITH " + ", ".join(parts) + " "
        x = r.random()
        if x < 0.1:
            return with_sql + self.aggregate_query()
        if x < 0.2:
            sig = [
                r.choices([BOOL, INT, TEXT, DATE], weights=[40, 25, 20, 15])[0]
                for _ in range(r.choice([1, 2]))
            ]
            left, _ = self.select_core(1, [], sig)
            right, _ = self.select_core(1, [], sig)
            op = r.choice(["UNION", "UNION ALL", "INTERSECT", "EXCEPT"])
            return f"{with_sql}{left} {op} {right}"
        sql, _ = self.select_core(2, [])
        return with_sql + sql
