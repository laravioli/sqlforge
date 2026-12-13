"""Composite trees through scopes, arrays over FROM items, aggregates, windows."""

from __future__ import annotations

import random
from dataclasses import dataclass, field
from typing import Any

# a type of the model: ("int",), ("text",), ("arr",), ("comp", name, fields), ("rec", fields),
# fields a tuple of (name, type)
Ty = tuple[Any, ...]
# a FROM item's columns: (name, type)
Cols = list[tuple[str, Ty]]

INT: Ty = ("int",)
TEXT: Ty = ("text",)
ARR: Ty = ("arr",)


def comp(name: str, fields: list[tuple[str, Ty]]) -> Ty:
    return ("comp", name, tuple(fields))


def rec(fields: list[tuple[str, Ty]]) -> Ty:
    return ("rec", tuple(fields))


def is_comp(t: Ty) -> bool:
    return t[0] in ("comp", "rec")


def fields_of(t: Ty) -> tuple[tuple[str, Ty], ...]:
    return t[2] if t[0] == "comp" else t[1]


def sql_type(t: Ty) -> str:
    return {"int": "int", "text": "text", "arr": "int[]"}.get(t[0]) or t[1]


@dataclass
class Schema:
    types: list
    tables: list  # (name, [(col, ty, notnull)])


def lit(rng: random.Random, ty: Ty, p_null: float) -> str:
    if rng.random() < p_null:
        return "NULL"
    match ty[0]:
        case "int":
            return str(rng.randint(-1, 2))
        case "text":
            return f"'s{rng.randint(0, 2)}'"
        case "arr":
            return rng.choice(["'{}'", "'{1}'", "'{NULL}'", "'{1,2}'"])
        case "comp":
            return (
                "ROW(" + ", ".join(lit(rng, ft, 0.4) for _, ft in ty[2]) + f")::{ty[1]}"
            )
    # a record: no literal of its own (none of the model's columns is one)
    return "NULL"


@dataclass
class Gen:
    rng: random.Random
    schema: Schema
    n: int = 0
    ctes: list = field(default_factory=list)
    features: set = field(default_factory=set)

    def fresh(self, p: str) -> str:
        self.n += 1
        return f"{p}{self.n}"

    # paths into a FROM item ---------------------------------------------
    def paths(self, alias: str, cols: Cols, max_len: int = 3):
        """(sql, type, length) for every column and dotted path"""
        out = []

        def walk(sql: str, ty: Ty, ln: int) -> None:
            out.append((sql, ty, ln))
            if is_comp(ty) and ln < max_len:
                for f, ft in fields_of(ty):
                    walk(f"({sql}).{f}", ft, ln + 1)

        for c, ty in cols:
            walk(f"{alias}.{c}", ty, 0)
        return out

    def pick_expr(self, alias: str, cols: Cols, ty: Ty):
        """an expression of type ty over the item, or a literal"""
        cands = [s for s, t, _ in self.paths(alias, cols) if t == ty]
        r = self.rng.random()
        if cands and r < 0.6:
            return self.rng.choice(cands)
        if r < 0.8:
            return f"NULL::{sql_type(ty)}"
        if ty[0] == "comp":
            self.features.add("row cast")
            return (
                "ROW("
                + ", ".join(self.pick_expr(alias, cols, ft) for _, ft in ty[2])
                + f")::{ty[1]}"
            )
        return lit(self.rng, ty, 0.0)

    def pred(self, alias: str, cols: Cols, depth: int = 0):
        rng = self.rng
        if depth < 1 and rng.random() < 0.3:
            op = rng.choice(["AND", "OR"])
            return f"({self.pred(alias, cols, 1)} {op} {self.pred(alias, cols, 1)})"
        sql, ty, _ = rng.choice(self.paths(alias, cols))
        if ty == INT and rng.random() < 0.4:
            return f"{sql} > 0"
        if is_comp(ty):
            self.features.add("row IS [NOT] NULL")
        return f"{sql} IS {rng.choice(['NOT NULL', 'NOT NULL', 'NULL'])}"

    def items(self, alias: str, cols: Cols, min_items: int = 1):
        rng = self.rng
        out = []  # (sql, name, ty)
        for _ in range(rng.randint(min_items, 3)):
            r = rng.random()
            name = self.fresh("k")
            if r < 0.35:
                self.features.add("whole-row ref")
                out.append((alias, name, rec(cols)))
            elif r < 0.6:
                c, ty = rng.choice(cols)
                out.append((f"{alias}.{c}", name, ty))
            elif r < 0.8:
                sql, ty, _ = rng.choice(self.paths(alias, cols))
                out.append((sql, name, ty))
            elif self.schema.types:
                ty = rng.choice(self.schema.types)
                self.features.add("row cast")
                out.append(
                    (
                        "ROW("
                        + ", ".join(self.pick_expr(alias, cols, ft) for _, ft in ty[2])
                        + f")::{ty[1]}",
                        name,
                        ty,
                    )
                )
            else:
                out.append(("1", name, INT))
        return out

    # FROM items ----------------------------------------------------------
    def rel(self, depth: int):
        """returns (from_sql, alias, cols)"""
        rng = self.rng
        alias = self.fresh("a")
        if depth == 0 or rng.random() < 0.2:
            name, cols = rng.choice(self.schema.tables)
            row = comp(name, [(c, ty) for c, ty, _ in cols])
            return f"{name} AS {alias}", alias, list(row[2])

        kind = rng.choices(["derived", "join", "union", "cte"], [5, 2, 2, 1])[0]
        if kind in ("derived", "cte"):
            isql, ia, icols = self.rel(depth - 1)
            items = self.items(ia, icols)
            where = f" WHERE {self.pred(ia, icols)}" if rng.random() < 0.5 else ""
            body = f"SELECT {', '.join(f'{s} AS {n}' for s, n, _ in items)} FROM {isql}{where}"
            cols = [(n, t) for _, n, t in items]
            if kind == "cte":
                self.features.add("cte")
                cname = self.fresh("c")
                self.ctes.append(f"{cname} AS ({body})")
                return f"{cname} AS {alias}", alias, cols
            self.features.add("derived")
            return f"({body}) AS {alias}", alias, cols

        if kind == "join":
            self.features.add("outer join")
            lsql, la, lcols = self.rel(depth - 1)
            rsql, ra, rcols = self.rel(depth - 1)
            jt = rng.choice(["LEFT", "LEFT", "FULL", "INNER"])
            lint = [s for s, t, _ in self.paths(la, lcols) if t == INT]
            rint = [s for s, t, _ in self.paths(ra, rcols) if t == INT]
            on = (
                f"{rng.choice(lint)} = {rng.choice(rint)}"
                if lint and rint and rng.random() < 0.8
                else "true"
            )
            items = [
                (la, self.fresh("k"), rec(lcols)),
                (ra, self.fresh("k"), rec(rcols)),
            ]
            body = f"SELECT {', '.join(f'{s} AS {n}' for s, n, _ in items)} FROM {lsql} {jt} JOIN {rsql} ON {on}"
            return f"({body}) AS {alias}", alias, [(n, t) for _, n, t in items]

        self.features.add("union all")
        isql, ia, icols = self.rel(depth - 1)
        items = self.items(ia, icols)
        sel = ", ".join(f"{s} AS {n}" for s, n, _ in items)
        body = (
            f"SELECT {sel} FROM {isql} WHERE {self.pred(ia, icols)} "
            f"UNION ALL SELECT {sel} FROM {isql} WHERE {self.pred(ia, icols)}"
        )
        return f"({body}) AS {alias}", alias, [(n, t) for _, n, t in items]

    def query(self):
        rng = self.rng
        fsql, a, cols = self.rel(rng.randint(1, 3))
        paths = self.paths(a, cols)
        deep = [p for p in paths if p[2] > 0]
        chosen = rng.sample(deep, min(len(deep), 4)) + rng.sample(
            paths, min(len(paths), 2)
        )
        sels = [s for s, _, _ in chosen]
        comps = [s for s, t, _ in paths if is_comp(t)]
        if comps and rng.random() < 0.5:
            sels.append(f"{rng.choice(comps)} IS NOT NULL")
        where = f" WHERE {self.pred(a, cols)}" if rng.random() < 0.5 else ""
        with_ = f"WITH {', '.join(self.ctes)} " if self.ctes else ""
        return f"{with_}SELECT {', '.join(f'{s} AS o{i}' for i, s in enumerate(sels))} FROM {fsql}{where}"


class AGen(Gen):
    def element(self, depth: int):
        """(from_sql, alias, element sql, element type, its SQL type or None) of an inner item"""
        isql, ia, icols = self.rel(depth)
        if (
            isql.split(" AS ")[0] in {n for n, _ in self.schema.tables}
            and self.rng.random() < 0.5
        ):
            name = isql.split(" AS ")[0]  # a table's row: a named composite
            return isql, ia, icols, ia, ("comp", name, tuple(icols)), name
        sql, ty, _ = self.rng.choice(self.paths(ia, icols))
        return isql, ia, icols, sql, ty, None if ty[0] == "rec" else sql_type(ty)

    def array(self, alias: str, cols: Cols, depth: int):
        """(sql, element type, element SQL type) of an array over the item alias/cols"""
        rng = self.rng
        kind = rng.choice(["agg", "agg", "sub", "ctor", "path"])
        ints = [s for s, t, _ in self.paths(alias, cols) if t == INT]
        if kind in ("agg", "sub"):
            isql, ia, icols, e, ty, st = self.element(depth)
            iints = [s for s, t, _ in self.paths(ia, icols) if t == INT]
            conds = []
            if rng.random() < 0.5:
                conds.append(self.pred(ia, icols))
            if ints and iints and rng.random() < 0.5:  # correlated with the outer item
                conds.append(f"{rng.choice(iints)} = {rng.choice(ints)}")
            where = f" WHERE {' AND '.join(conds)}" if conds else ""
            if kind == "sub":
                return f"ARRAY(SELECT {e} FROM {isql}{where})", ty, st
            agg = rng.choice(
                [f"array_agg({e})", f"array_agg({e})", f"array_agg(DISTINCT {e})"]
            )
            if rng.random() < 0.3:
                agg += f" FILTER (WHERE {self.pred(ia, icols)})"
            return f"(SELECT {agg} FROM {isql}{where})", ty, st
        paths = self.paths(alias, cols)
        if kind == "ctor":
            _sql, ty, _ = rng.choice(paths)
            same = [s for s, t, _ in paths if t == ty]
            items = [rng.choice(same) for _ in range(rng.randint(1, 2))]
            if rng.random() < 0.3 and ty[0] != "rec":
                items.append(f"NULL::{sql_type(ty)}")
            return (
                f"ARRAY[{', '.join(items)}]",
                ty,
                None if ty[0] == "rec" else sql_type(ty),
            )
        arrs = [s for s, t, _ in paths if t[0] == "arr"]
        if arrs:
            return rng.choice(arrs), INT, "int"
        return f"ARRAY[{rng.choice(ints) if ints else '1'}]", INT, "int"

    def wrap(self, arr: str, st: str | None, alias: str, cols: Cols, depth: int):
        """maybe COALESCE, CASE or NULLIF over the array"""
        rng = self.rng
        r = rng.random()
        if st is None or r < 0.5:
            return arr
        empty = rng.choice(["'{}'", f"'{{}}'::{st}[]", f"ARRAY[]::{st}[]"])
        if r < 0.7:
            return f"COALESCE({arr}, {empty})"
        if r < 0.85:
            return f"CASE WHEN {self.pred(alias, cols)} THEN {arr} ELSE {rng.choice([empty, f'NULL::{st}[]', arr])} END"
        return f"NULLIF({arr}, {empty})"

    def query(self):
        rng = self.rng
        fsql, a, cols = self.rel(rng.randint(0, 2))
        arr, ty, st = self.array(a, cols, rng.randint(0, 2))
        arr = self.wrap(arr, st, a, cols, 1)
        body = f"SELECT {arr} AS arr, {a}.{cols[0][0]} AS k FROM {fsql}"
        sels = ["x.arr", "x.arr[1]", "x.arr[1:2]"]
        if is_comp(ty) and ty[0] == "comp":
            f, _ = rng.choice(list(ty[2]))
            sels.append(f"(x.arr[1]).{f}")
            conds = [
                "NOT (x.arr[1] IS NULL)",
                f"(x.arr[1]).{f} IS NOT NULL",
                "x.arr[1] IS NOT NULL",
            ]
        else:
            conds = ["x.arr[1] IS NOT NULL", "x.arr[1] IS NULL", "x.arr IS NOT NULL"]
        where = f" WHERE {rng.choice(conds)}" if rng.random() < 0.5 else ""
        with_ = f"WITH {', '.join(self.ctes)} " if self.ctes else ""
        return f"{with_}SELECT {', '.join(f'{s} AS o{i}' for i, s in enumerate(sels))} FROM ({body}) AS x{where}"


SCALARS = (INT, TEXT, ARR)  # types min, max, ORDER BY and PARTITION BY accept


class GGen(AGen):
    def typed(self, alias: str, cols: Cols, *types: Ty):
        """the paths of the item with one of these types"""
        return [s for s, t, _ in self.paths(alias, cols) if t in types]

    def agg(self, alias: str, cols: Cols):
        """an aggregate over the item's rows, maybe with FILTER"""
        rng = self.rng
        x = rng.choice(self.paths(alias, cols))[0]
        ints, texts = self.typed(alias, cols, INT), self.typed(alias, cols, TEXT)
        scal = self.typed(alias, cols, *SCALARS) or [x]
        options = [
            "count(*)",
            f"count({x})",
            f"array_agg({x})",
            f"array_agg(DISTINCT {x})",
        ]
        options += [f"json_agg({x})", f"jsonb_agg({x})", f"max({rng.choice(scal)})"]
        options += [f"min({rng.choice(scal)})"]
        if ints:
            i = rng.choice(ints)
            options += [
                f"sum({i})",
                f"avg({i})",
                f"bool_and({i} > 0)",
                f"every({i} > 0)",
            ]
            options += [f"bool_or({i} > 0)", f"array_agg({i} ORDER BY {i} DESC)"]
        if texts:
            options.append(f"string_agg({rng.choice(texts)}, ',')")
        agg = rng.choice(options)
        if rng.random() < 0.3:
            agg += f" FILTER (WHERE {self.pred(alias, cols)})"
        return agg

    def grouped(self, depth: int):
        """(select list, FROM ... tail) of a grouped or plain aggregate over a random item"""
        rng = self.rng
        fsql, a, cols = self.rel(depth)
        paths = [s for s, _, _ in self.paths(a, cols)]
        keys = rng.sample(paths, min(len(paths), rng.choice([0, 1, 1, 2])))
        aggs = [self.agg(a, cols) for _ in range(rng.randint(1, 3))]
        if keys and rng.random() < 0.2:  # a window over the groups
            aggs.append(
                rng.choice(["sum(count(*)) OVER ()", "rank() OVER (ORDER BY count(*))"])
            )
        tail = f" FROM {fsql}"
        if rng.random() < 0.5:
            tail += f" WHERE {self.pred(a, cols)}"
        if keys:
            tail += f" GROUP BY {', '.join(keys)}"
        if rng.random() < 0.4:
            conds = [
                "count(*) > 1",
                f"{aggs[0]} IS NOT NULL",
                *(f"{k} IS NOT NULL" for k in keys),
            ]
            tail += f" HAVING {rng.choice(conds)}"
        return [*keys, *aggs], tail

    def scalar(self, depth: int):
        """(select list, tail): an item's column, and a correlated aggregate subquery"""
        rng = self.rng
        fsql, a, cols = self.rel(depth)
        isql, b, icols = self.rel(0)
        outer, inner = self.typed(a, cols, INT), self.typed(b, icols, INT)
        where = (
            f" WHERE {rng.choice(inner)} = {rng.choice(outer)}"
            if outer and inner
            else ""
        )
        cut = rng.choice(
            ["", "", "", " LIMIT 1", " LIMIT 0", " OFFSET 1"]
        )  # maybe no row
        sub = f"(SELECT {self.agg(b, icols)} FROM {isql}{where}{cut})"
        return [rng.choice(self.paths(a, cols))[0], sub], f" FROM {fsql}"

    def windowed(self, depth: int):
        """(select list, tail): window functions over random partitions and frames"""
        rng = self.rng
        fsql, a, cols = self.rel(depth)
        paths = [s for s, _, _ in self.paths(a, cols)]
        scal, ints = self.typed(a, cols, *SCALARS), self.typed(a, cols, INT)
        x = rng.choice(scal or paths)
        over = []
        if rng.random() < 0.5:
            over.append(f"PARTITION BY {rng.choice(paths)}")
        if scal and rng.random() < 0.6:
            over.append(f"ORDER BY {rng.choice(scal)}")
            frames = [
                "ROWS BETWEEN 1 PRECEDING AND 1 PRECEDING",
                "ROWS UNBOUNDED PRECEDING",
            ]
            frames += ["ROWS BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING", "", ""]
            over.append(rng.choice(frames))
        funcs = ["row_number()", "rank()", "dense_rank()", "count(*)", f"count({x})"]
        funcs += [f"max({x})", f"array_agg({x})", f"json_agg({x})", f"first_value({x})"]
        funcs += [f"last_value({x})", f"lag({x})", f"lead({x})", f"nth_value({x}, 2)"]
        if ints:
            funcs += [f"sum({ints[0]})", f"avg({ints[0]})", f"lag({ints[0]}, 1, 0)"]
        window = f" OVER ({' '.join(o for o in over if o)})"
        tail = f" FROM {fsql}"
        if rng.random() < 0.4:
            tail += f" WHERE {self.pred(a, cols)}"
        return [x, *(f + window for f in rng.sample(funcs, 2))], tail

    def json_args(self, alias: str, cols: Cols):
        """two values to build JSON from"""
        paths = [s for s, _, _ in self.paths(alias, cols)]
        return self.rng.choice(paths), self.rng.choice(paths)

    def from_set(self, depth: int):
        """(select list, tail): a set-returning function beside a random item"""
        rng = self.rng
        fsql, a, cols = self.rel(depth)
        u, ints = self.fresh("u"), self.typed(a, cols, INT)
        x, y = self.json_args(a, cols)
        kind = rng.choice(["unnest", "unnest", "zip", "series", "elements", "each"])
        if kind == "unnest":
            arr, ty, _ = self.array(a, cols, depth)
            arr = self.wrap(arr, None, a, cols, 1)
            ordinal = rng.random() < 0.4 and not is_comp(ty)
            src = f"unnest({arr}){' WITH ORDINALITY' if ordinal else ''}"
            if is_comp(ty):  # its fields are its columns, under their names
                field = (ty[2] if ty[0] == "comp" else ty[1])[0][0]
                src, outs = f"{src} AS {u}", [f"{u}.{field}"]
            else:
                src, outs = f"{src} AS {u}(e{', n' if ordinal else ''})", [f"{u}.e"]
                outs += [f"{u}.n"] if ordinal else []
        elif kind == "zip":
            a1, _, _ = self.array(a, cols, depth)
            a2, _, _ = self.array(a, cols, depth)
            src, outs = f"unnest({a1}, {a2}) AS {u}(p, q)", [f"{u}.p", f"{u}.q"]
        elif kind == "series":
            hi = rng.choice(ints) if ints else "2"
            src, outs = f"generate_series(1, {hi}) AS {u}(i)", [f"{u}.i"]
        elif kind == "elements":
            fn = rng.choice(["jsonb_array_elements", "jsonb_array_elements_text"])
            src, outs = f"{fn}(jsonb_build_array({x}, {y})) AS {u}", [f"{u}.value"]
        else:
            fn = rng.choice(["jsonb_each", "jsonb_each_text"])
            obj = rng.choice(
                [f"jsonb_build_object('a', {x}, 'b', {y})", f"to_jsonb({x})"]
            )
            obj = f"CASE WHEN jsonb_typeof({obj}) = 'object' THEN {obj} END"
            src, outs = f"{fn}({obj}) AS {u}", [f"{u}.key", f"{u}.value"]
        join = rng.choice([f", {src}", f" CROSS JOIN LATERAL {src}"])
        join = rng.choice([join, join, f" LEFT JOIN LATERAL {src} ON true"])
        tail = f" FROM {fsql}{join}"
        if rng.random() < 0.4:
            tail += (
                f" WHERE {rng.choice([f'{outs[0]} IS NOT NULL', self.pred(a, cols)])}"
            )
        return [*outs, rng.choice(self.paths(a, cols))[0]], tail

    def select_set(self, depth: int):
        """(select list, tail): set-returning calls in the select list, maybe zipped"""
        rng = self.rng
        fsql, a, cols = self.rel(depth)
        arr, _, _ = self.array(a, cols, depth)
        ints = self.typed(a, cols, INT)
        sels = [f"unnest({arr})"]
        if rng.random() < 0.5:  # zipped: the shorter one is NULL once it runs out
            other, _, _ = self.array(a, cols, depth)
            sels.append(
                rng.choice(
                    [
                        f"generate_series(1, {ints[0] if ints else 2})",
                        f"unnest({other})",
                    ]
                )
            )
        return [*sels, rng.choice(self.paths(a, cols))[0]], f" FROM {fsql}"

    def json(self, depth: int):
        """(select list, tail): JSON operators over a random item"""
        rng = self.rng
        fsql, a, cols = self.rel(depth)
        x, y = self.json_args(a, cols)
        exprs = [
            f"jsonb_build_object('k', {x})->'k'",
            f"jsonb_build_object('k', {x})->>'k'",
        ]
        exprs += [
            f"jsonb_build_array({x}, {y})->>1",
            f"to_jsonb({x})",
            f"to_jsonb({a})",
        ]
        exprs += [f"jsonb_typeof(to_jsonb({x}))", f"to_jsonb({a})->>'{cols[0][0]}'"]
        exprs += [f"jsonb_build_object('k', {x}) ? 'k'", f"jsonb_build_array({x})->>0"]
        sels = rng.sample(exprs, 3)
        tail = f" FROM {fsql}"
        if rng.random() < 0.5:
            tail += f" WHERE {rng.choice(sels)} IS NOT NULL"
        return sels, tail

    def query(self):
        rng = self.rng
        make = rng.choice(
            [self.grouped] * 3
            + [self.scalar, self.windowed, self.from_set] * 2
            + [self.select_set, self.json]
        )
        sels, tail = make(rng.randint(0, 2))
        body = f"SELECT {', '.join(f'{s} AS o{i}' for i, s in enumerate(sels))}{tail}"
        if make == self.grouped and rng.random() < 0.4:  # read back under a condition
            outs = ", ".join(f"x.o{i} AS o{i}" for i in range(len(sels)))
            cond = (
                f"x.o{rng.randrange(len(sels))} IS {rng.choice(['NOT NULL', 'NULL'])}"
            )
            body = f"SELECT {outs} FROM ({body}) AS x WHERE {cond}"
        if rng.random() < 0.1:
            body += rng.choice([" LIMIT 1", " OFFSET 1"])
        with_ = f"WITH {', '.join(self.ctes)} " if self.ctes else ""
        return with_ + body


# the test database's nested composites, in the model of the generators
_PR, _PAIR = (
    comp("rv.pr", [("x", INT), ("y", TEXT)]),
    comp("pz.pair", [("a", INT), ("b", INT)]),
)
_ACC = comp("rv.acc", [("id", INT), ("name", TEXT), ("note", TEXT), ("n", INT)])
_ACCT = comp("fz.acct", [("id", INT), ("name", TEXT), ("email", TEXT), ("score", INT)])
_FZPAIR, _ADDR = (
    comp("fz.pair", [("x", INT), ("y", TEXT)]),
    comp("fz.addr", [("street", TEXT), ("zip", INT)]),
)
_PZPR = comp("pz.pr", [("x", INT), ("y", TEXT)])
_TRIPLE = comp("pz.triple", [("x", INT), ("y", TEXT), ("z", _PAIR)])
SCHEMAS = [
    Schema(
        [_PR, comp("rv.nest", [("p", _PR), ("z", INT)]), _ACC],
        [
            (
                "rv.t",
                [
                    ("id", INT, True),
                    ("r", _PR, False),
                    ("s", TEXT, False),
                    ("ar", _ACC, False),
                    ("nr", comp("rv.nest", [("p", _PR), ("z", INT)]), False),
                ],
            ),
            (
                "rv.acc",
                [
                    ("id", INT, True),
                    ("name", TEXT, True),
                    ("note", TEXT, False),
                    ("n", INT, False),
                ],
            ),
            ("rv.opt", [("id", INT, False), ("note", TEXT, False)]),
        ],
    ),
    Schema(
        [_ACCT, _FZPAIR, _ADDR],
        [
            (
                "fz.acct",
                [
                    ("id", INT, True),
                    ("name", TEXT, True),
                    ("email", TEXT, False),
                    ("score", INT, False),
                ],
            ),
            (
                "fz.orders",
                [
                    ("id", INT, True),
                    ("acct_id", INT, False),
                    ("total", INT, True),
                    ("note", TEXT, False),
                ],
            ),
            ("fz.nest", [("id", INT, True), ("p", _FZPAIR, True)]),
            (
                "fz.t",
                [
                    ("id", INT, True),
                    ("x", INT, False),
                    ("a", _ADDR, True),
                    ("arr", ARR, False),
                ],
            ),
        ],
    ),
    Schema(
        [_PAIR, _TRIPLE, _PZPR],
        [
            (
                "pz.t2",
                [
                    ("id", INT, True),
                    ("a", INT, False),
                    ("b", INT, True),
                    ("c", TEXT, False),
                    ("p", _PAIR, False),
                    ("x", _TRIPLE, False),
                ],
            ),
            (
                "pz.t1",
                [
                    ("id", INT, True),
                    ("a", INT, False),
                    ("b", INT, True),
                    ("c", TEXT, False),
                    ("d", TEXT, True),
                    ("p", _PAIR, False),
                    ("q", _PAIR, False),
                    ("arr", ARR, False),
                ],
            ),
            (
                "pz.t",
                [
                    ("id", INT, True),
                    ("a", INT, False),
                    ("c", INT, True),
                    ("s", TEXT, False),
                    ("s2", TEXT, True),
                    ("arr", ARR, False),
                    ("r", _PZPR, False),
                    ("rn", _PZPR, True),
                ],
            ),
        ],
    ),
]
PATH = ()


def _make(kind: type[Gen], seed: int, n: int) -> list[str]:
    rng = random.Random(f"{kind.__name__}:{seed}")
    return [kind(rng, SCHEMAS[i % len(SCHEMAS)]).query() for i in range(n)]


def generate(seed: int, n: int) -> list[str]:
    return _make(Gen, seed, n)


def generate_arrays(seed: int, n: int) -> list[str]:
    return _make(AGen, seed, n)


def generate_rows(seed: int, n: int) -> list[str]:
    return _make(GGen, seed, n)
