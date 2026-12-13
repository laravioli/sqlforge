"""Queries that stress name resolution on zz_names, and zz_names' own data sets."""

from __future__ import annotations

import random
from dataclasses import dataclass, field
from typing import TYPE_CHECKING

from support.corpus import CATALOG, statements
from support.oracle import Observed, contradictions, observe

if TYPE_CHECKING:
    from support.pipeline import Run
    from support.suite import Suite

SCHEMA = "zz_names"
PATH = (SCHEMA,)

# table -> its columns, in order (v is text, every other column int)
TABLES: dict[str, tuple[str, ...]] = {
    "a": ("id", "k", "x", "v"),
    "b": ("id", "k", "y", "v"),
    "c": ("id", "k", "x", "y"),
    "t": ("t", "id", "k"),
    "x": ("id", "a", "k"),
}
TEXT = frozenset({"v"})
# aliases, WITH query names and output names that collide with tables and columns on purpose
ALIASES = ("a", "b", "c", "t", "x", "k", "id", "s", "q", "u")
WITH_NAMES = ("a", "b", "c", "w", "s")
OUT_NAMES = ("k", "x", "id", "t", "a", "n", "p", "y")


@dataclass
class Item:
    """a FROM item as a level shows it: its name (alias, table or WITH query; None for a subquery
    without alias or a USING join's merged columns) and its columns (name, type)"""

    name: str | None
    cols: list[tuple[str, str]]
    hidden: set[str] = field(
        default_factory=set
    )  # merged by a USING join: not visible unqualified

    def visible(self) -> list[tuple[str, str]]:
        return [(n, t) for n, t in self.cols if n not in self.hidden]


@dataclass
class Query:
    """a SELECT or set operation as text, with its output columns (name, type)"""

    sql: str
    outs: list[tuple[str, str]]


class Gen:
    def __init__(self, rng: random.Random):
        self.rng = rng

    def pick(self, xs: list | tuple):
        return self.rng.choice(list(xs))

    def chance(self, p: float) -> bool:
        return self.rng.random() < p

    # -- names ----------------------------------------------------------------------------------

    @staticmethod
    def unique_at(level: list[Item], name: str) -> bool:
        return sum(1 for it in level for n, _ in it.visible() if n == name) == 1

    @staticmethod
    def shows(level: list[Item], name: str) -> bool:
        return any(n == name for it in level for n, _ in it.visible())

    def column(
        self, levels: list[list[Item]], want: str = "int", outer: float = 0.25
    ) -> str | None:
        """a column of a level (the innermost first; an outer one with probability outer), written
        unqualified when PostgreSQL would find it, else qualified by its item's name"""
        order = list(range(len(levels)))
        if len(levels) > 1 and self.chance(outer):
            order = order[1:] + order[:1]
        for depth in order:
            # a name that isn't an identifier (?column?) can't be written: never picked
            cands = [
                (it, n)
                for it in levels[depth]
                for n, t in it.cols
                if t == want and n.isidentifier()
            ]
            if not cands:
                continue
            it, n = self.pick(cands)
            inner = levels[:depth]
            unqualified_ok = (
                n not in it.hidden
                and self.unique_at(levels[depth], n)
                and not any(self.shows(lv, n) for lv in inner)
            )
            qualified_ok = it.name is not None and not any(
                i.name == it.name for lv in inner for i in lv
            )
            if unqualified_ok and (not qualified_ok or self.chance(0.5)):
                return n
            if qualified_ok:
                return f"{it.name}.{n}"
            if unqualified_ok:
                return n
        return None

    def int_expr(
        self, levels: list[list[Item]], ctes: list[dict[str, Query]], depth: int
    ) -> str:
        """an int expression (a column, arithmetic, COALESCE, CASE, a scalar subquery)"""
        col = self.column(levels) or "1"
        r = self.rng.random()
        if r < 0.5 or (depth >= 2 and r >= 0.8):
            return col
        if r < 0.55:
            return f"{col} + 1"
        if r < 0.65:
            return f"COALESCE({col}, {self.column(levels) or '0'})"
        if r < 0.8:
            return f"CASE WHEN {col} IS NULL THEN {self.column(levels) or '0'} ELSE {col} END"
        return self.scalar(levels, ctes, depth)

    def scalar(
        self, levels: list[list[Item]], ctes: list[dict[str, Query]], depth: int
    ) -> str:
        """a scalar subquery that returns one row: an aggregate, or a FROM-less select of an outer name"""
        if self.chance(0.15):
            return f"(SELECT {self.column(levels, outer=1.0) or '1'})"
        sub = self.select(levels, ctes, depth + 1, outs=0)
        inner = sub.levels
        agg = self.pick(["max", "min", "count", "sum"])
        # an aggregate of outer columns belongs to the outer query (agglevelsup), which the
        # engine doesn't model yet: the argument comes from the subquery's own FROM only
        arg = self.column([inner], outer=0.0) or "1"
        where = (
            f" WHERE {self.pred([inner, *levels], ctes, depth + 1)}"
            if self.chance(0.6)
            else ""
        )
        return f"(SELECT {agg}({arg}) FROM {sub.from_sql}{where})"

    def pred(
        self, levels: list[list[Item]], ctes: list[dict[str, Query]], depth: int
    ) -> str:
        r = self.rng.random()
        a = self.column(levels) or "1"
        if r < 0.35:
            return f"{a} = {self.column(levels) or '1'}"
        if r < 0.5:
            return f"{a} IS {self.pick(['', 'NOT '])}NULL"
        if r < 0.6:
            return f"{a} > 1"
        if depth >= 2:
            return f"{a} = {self.column(levels) or '1'}"
        if r < 0.8:
            sub = self.select(levels, ctes, depth + 1, outs=0)
            where = (
                f" WHERE {self.pred([sub.levels, *levels], ctes, depth + 1)}"
                if self.chance(0.8)
                else ""
            )
            return (
                f"{self.pick(['', 'NOT '])}EXISTS (SELECT 1 FROM {sub.from_sql}{where})"
            )
        sub = self.select(levels, ctes, depth + 1, outs=0)
        col = self.column([sub.levels, *levels], outer=0.2) or "1"
        return f"{a} {self.pick(['IN', 'NOT IN'])} (SELECT {col} FROM {sub.from_sql})"

    # -- FROM -----------------------------------------------------------------------------------

    def alias(self, taken: set[str]) -> str:
        free = [a for a in ALIASES if a not in taken]
        return self.pick(free) if free else f"z{len(taken)}"

    def col_list(
        self, cols: list[tuple[str, str]]
    ) -> tuple[str, list[tuple[str, str]]]:
        """an alias column list renaming the first columns, or none"""
        if not cols or not self.chance(0.2):
            return "", cols
        n = self.rng.randint(1, min(2, len(cols)))
        names = [self.pick(OUT_NAMES + ("i1", "i2")) for _ in range(n)]
        if len(set(names)) < n:
            return "", cols
        renamed = [(nm, t) for nm, (_, t) in zip(names, cols)] + cols[n:]
        return f"({', '.join(names)})", renamed

    def table(
        self, taken: set[str], ctes: list[dict[str, Query]]
    ) -> tuple[str, list[Item]]:
        """a table or a WITH query, with an alias, an alias column list, or as written"""
        # the innermost WITH comes last in ctes and hides an outer query of the same name
        visible = {name: q for scope in ctes for name, q in scope.items()}
        if visible and self.chance(0.4):
            name = self.pick(sorted(visible))
            cols = list(visible[name].outs)
        else:
            name = self.pick(sorted(TABLES))
            cols = [(c, "text" if c in TEXT else "int") for c in TABLES[name]]
        if name in taken or self.chance(0.5):
            al = self.alias(taken)
            collist, cols = self.col_list(cols)
            taken.add(al)
            return f"{name} AS {al}{collist}", [Item(al, cols)]
        taken.add(name)
        return name, [Item(name, cols)]

    def subquery(
        self,
        levels: list[list[Item]],
        left: list[Item],
        ctes: list[dict[str, Query]],
        depth: int,
        taken: set[str],
    ) -> tuple[str, list[Item]]:
        lateral = bool(left) and self.chance(0.35)
        around = (
            [left, *levels] if lateral else levels
        )  # LATERAL sees the items on its left
        q = self.query(around, ctes, depth + 1)
        prefix = "LATERAL " if lateral else ""
        if self.chance(
            0.15
        ):  # PostgreSQL 16+: no alias, its columns read unqualified only
            return f"{prefix}({q.sql})", [Item(None, list(q.outs))]
        al = self.alias(taken)
        taken.add(al)
        collist, cols = self.col_list(list(q.outs))
        return f"{prefix}({q.sql}) AS {al}{collist}", [Item(al, cols)]

    def from_item(
        self,
        levels: list[list[Item]],
        left: list[Item],
        ctes: list[dict[str, Query]],
        depth: int,
        taken: set[str],
        joins: int = 0,
    ) -> tuple[str, list[Item], bool]:
        """a FROM item (a table, a WITH query, a subquery, a join), the items it shows, and whether
        it is a join (a join on a join's right side is written in parentheses, so that PostgreSQL
        reads it as built: L CROSS JOIN r1 JOIN r2 ON p would join L and r1 first)"""
        r = self.rng.random()
        if depth < 2 and r < 0.15:
            return (*self.subquery(levels, left, ctes, depth, taken), False)
        if joins < 2 and r < (0.45 if joins == 0 else 0.3):
            return (*self.join(levels, left, ctes, depth, taken, joins), True)
        return (*self.table(taken, ctes), False)

    def join(
        self,
        levels: list[list[Item]],
        left_items: list[Item],
        ctes: list[dict[str, Query]],
        depth: int,
        taken: set[str],
        joins: int,
    ) -> tuple[str, list[Item]]:
        lsql, left, _ = self.from_item(
            levels, left_items, ctes, depth, taken, joins + 1
        )
        rsql, right, nested = self.from_item(
            levels, left_items + left, ctes, depth, taken, joins + 1
        )
        if nested:
            rsql = f"({rsql})"
        kind = self.pick(
            [
                "JOIN",
                "JOIN",
                "LEFT JOIN",
                "RIGHT JOIN",
                "FULL JOIN",
                "CROSS JOIN",
                "NATURAL",
            ]
        )
        lvis = {n: t for it in left for n, t in it.visible() if self.unique_at(left, n)}
        rvis = {
            n: t for it in right for n, t in it.visible() if self.unique_at(right, n)
        }
        common = [n for n in lvis if n in rvis and lvis[n] == rvis[n]]
        if kind == "CROSS JOIN":
            return f"{lsql} CROSS JOIN {rsql}", left + right
        if kind == "NATURAL":
            sides = self.pick(["", "LEFT ", "FULL "])
            return self._merged(
                f"{lsql} NATURAL {sides}JOIN {rsql}",
                left,
                right,
                [n for n in lvis if n in rvis],
                lvis,
            )
        if common and self.chance(0.5):
            using = self.rng.sample(common, self.rng.randint(1, min(2, len(common))))
            return self._merged(
                f"{lsql} {kind} {rsql} USING ({', '.join(using)})",
                left,
                right,
                using,
                lvis,
            )
        on = self.pred([left + right, *levels], ctes, depth)
        return f"{lsql} {kind} {rsql} ON {on}", left + right

    @staticmethod
    def _merged(
        sql: str,
        left: list[Item],
        right: list[Item],
        names: list[str],
        types: dict[str, str],
    ) -> tuple[str, list[Item]]:
        """a USING or NATURAL join: its merged columns first, each visible once, the sides' copies hidden"""
        for it in left + right:
            it.hidden |= {n for n in names if any(c == n for c, _ in it.cols)}
        return sql, [Item(None, [(n, types[n]) for n in names]), *left, *right]

    # -- SELECT ---------------------------------------------------------------------------------

    @dataclass
    class Select:
        from_sql: str
        levels: list[Item]

    def select(
        self,
        levels: list[list[Item]],
        ctes: list[dict[str, Query]],
        depth: int,
        outs: int,
    ) -> Gen.Select:
        """a FROM clause (and nothing else when outs is 0): the subquery bodies of scalar, EXISTS, IN"""
        taken: set[str] = set()
        parts, here = [], []
        for _ in range(1 if self.chance(0.6) else 2):
            sql, items, _ = self.from_item(levels, here, ctes, depth, taken)
            parts.append(sql)
            here += items
        return Gen.Select(", ".join(parts), here)

    def target(
        self,
        here: list[Item],
        levels: list[list[Item]],
        ctes: list[dict[str, Query]],
        depth: int,
    ) -> tuple[str, list[tuple[str, str]]]:
        """one select-list item and the output columns it gives"""
        scope = [here, *levels]
        r = self.rng.random()
        named = [it for it in here if it.name is not None]
        if r < 0.06 and here:
            return "*", [c for it in here for c in it.visible()]
        if r < 0.12 and named:
            it = self.pick(named)
            return f"{it.name}.*", list(it.cols)
        if (
            r < 0.17 and named
        ):  # a whole row: unqualified, PostgreSQL may also find a column of that name
            it = self.pick(named)
            return it.name, [(it.name, "row")]
        if r < 0.24 and named:
            it = self.pick(named)
            ints = [n for n, t in it.cols if t == "int" and n.isidentifier()]
            if ints:
                n = self.pick(ints)
                return f"({it.name}).{n}", [(n, "int")]
        if r < 0.32:
            col = self.column(scope, want="text")
            if col is not None:
                return col, [(col.split(".")[-1], "text")]
        expr = self.int_expr(scope, ctes, depth)
        if self.chance(0.5):
            out = self.pick(OUT_NAMES)
            return f"{expr} AS {out}", [(out, "int")]
        last = expr.split(".")[-1]
        name = (
            last
            if expr.replace(".", "").replace("_", "").isalnum() and last.isidentifier()
            else "?column?"
        )
        return expr, [(name, "int")]

    def plain(
        self,
        levels: list[list[Item]],
        ctes: list[dict[str, Query]],
        depth: int,
        ints: int = 0,
    ) -> Query:
        """SELECT ... FROM ... [WHERE ...]; ints: that many int outputs (a set operation's side), 0 for any"""
        sel = self.select(levels, ctes, depth, outs=1)
        here = sel.levels
        targets, outs = [], []
        for _ in range(ints or self.rng.randint(1, 3)):
            if ints:
                expr = self.int_expr([here, *levels], ctes, depth)
                out = self.pick(OUT_NAMES)
                targets.append(f"{expr} AS {out}")
                outs.append((out, "int"))
            else:
                sql, o = self.target(here, levels, ctes, depth)
                targets.append(sql)
                outs += o
        where = (
            f" WHERE {self.pred([here, *levels], ctes, depth)}"
            if self.chance(0.5)
            else ""
        )
        return Query(f"SELECT {', '.join(targets)} FROM {sel.from_sql}{where}", outs)

    def query(
        self, levels: list[list[Item]], ctes: list[dict[str, Query]], depth: int
    ) -> Query:
        """a query: [WITH ...] a SELECT or a set operation"""
        with_sql, ctes = self.with_clause(levels, ctes, depth)
        if self.chance(0.15):
            n = self.rng.randint(1, 2)
            left, right = (
                self.plain(levels, ctes, depth, n),
                self.plain(levels, ctes, depth, n),
            )
            op = self.pick(["UNION", "UNION ALL", "INTERSECT", "EXCEPT", "EXCEPT ALL"])
            return Query(f"{with_sql}{left.sql} {op} {right.sql}", left.outs)
        q = self.plain(levels, ctes, depth)
        return Query(with_sql + q.sql, q.outs)

    def with_clause(
        self, levels: list[list[Item]], ctes: list[dict[str, Query]], depth: int
    ) -> tuple[str, list[dict[str, Query]]]:
        """WITH a AS (...), b AS (...): each sees the ones before it, and the levels around its SELECT"""
        if depth >= 2 or not self.chance(0.35 if depth == 0 else 0.1):
            return "", ctes
        defined: dict[str, Query] = {}
        parts = []
        for _ in range(self.rng.randint(1, 2)):
            name = self.pick([n for n in WITH_NAMES if n not in defined] or ["w2"])
            q = self.query(levels, [*ctes, dict(defined)], depth + 1)
            collist, outs = self.col_list(list(q.outs))
            defined[name] = Query(q.sql, outs)
            parts.append(f"{name}{collist} AS ({q.sql})")
        return f"WITH {', '.join(parts)} ", [*ctes, defined]


def generate(seed: int, n: int) -> list[str]:
    """n queries for seed"""
    out = []
    for i in range(n):
        g = Gen(random.Random(f"names:{seed}:{i}"))
        out.append(g.query([], [], 0).sql)
    return out


# -- data sets: each value column holds values no other column holds ----------------------

# beside TABLES: a quoted mixed-case name, whose "X" and x are two columns
QUOTED: dict[str, tuple[str, ...]] = {'"M"': ('"X"', "x", "id")}


def data(rng: random.Random) -> dict[str, list[tuple[object, ...]]]:
    """one data set: 0 to 4 rows per table, ids from 1 to 5"""

    def maybe(v: object) -> object:
        return None if rng.random() < 0.25 else v

    out: dict[str, list[tuple[object, ...]]] = {}
    for table in TABLES:
        ids = rng.sample(range(1, 6), rng.choice([0, 1, 2, 3, 4]))
        rows = []
        for i in ids:
            k = rng.choice([1, 2, 3, None])
            rows.append(
                {
                    "a": (i, k, maybe(100 + i), maybe(f"a{i}")),
                    "b": (i, k, maybe(200 + i), maybe(f"b{i}")),
                    "c": (i, k, maybe(300 + i), maybe(310 + i)),
                    "t": (maybe(400 + i), i, k),
                    "x": (i, maybe(500 + i), k),
                }[table]
            )
        out[table] = rows
    m_ids = rng.sample(range(1, 6), rng.choice([0, 2, 3]))
    out['"M"'] = [(None if rng.random() < 0.25 else 600 + i, 610 + i, i) for i in m_ids]
    return out


def _literal(v: object) -> str:
    return "NULL" if v is None else f"'{v}'" if isinstance(v, str) else str(v)


def load(suite: Suite, k: int) -> None:
    """data set k of the session's seed, in place of zz_names' rows"""
    db = suite.db
    db.execute("TRUNCATE " + ", ".join(f"{SCHEMA}.{t}" for t in (*TABLES, *QUOTED)))
    for table, rows in data(random.Random(f"names-data:{suite.seed}:{k}")).items():
        if rows:
            values = ", ".join("(" + ", ".join(map(_literal, r)) + ")" for r in rows)
            db.execute(f"INSERT INTO {SCHEMA}.{table} VALUES {values}")


def unsound(suite: Suite, runs: dict[str, tuple[str, Run]]) -> dict[str, list[str]]:
    """id -> what zz_names' data sets contradict in the engine's claims (an engine failure
    too), for the statements the engine read; statements of PATH, already run"""
    out: dict[str, list[str]] = {sid: [] for sid in runs}
    seen = {sid: Observed() for sid in runs}
    for sid, (_, run) in runs.items():
        if run.status == "crash":
            out[sid].append(f"the engine failed: {run.error}")
    for k in range(suite.datasets):
        load(suite, k)
        suite.db.execute(f"SET search_path = {', '.join(PATH)}")
        try:
            for sid, (sql, run) in runs.items():
                if run.status == "ok":
                    observe(
                        suite.db, sql, run.claims, run.arrays, suite.notnull, seen[sid]
                    )
        finally:
            suite.db.execute(statements(CATALOG)["reset_search_path"])
    for sid, (_, run) in runs.items():
        if run.status == "ok":
            out[sid] += contradictions(run.claims, seen[sid])
    return out
