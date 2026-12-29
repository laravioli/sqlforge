"""Queries with built-in and fx's user functions, aggregates, FROM functions."""

from __future__ import annotations

import random
from collections.abc import Callable

from .general import Gen

PATH = ("pz", "public")


def generate(seed: int, n: int) -> list[str]:
    gen = GenFn(random.Random(f"functions:{seed}"))
    return [gen.query() for _ in range(n)]


AGGS_INT = [
    "max",
    "min",
    "sum",
    "avg",
    "count",
    "bit_or",
    "any_value",
    "stddev",
    "fx.cnt",
    "fx.last",
]


class GenFn(Gen):
    """expressions and queries with functions; a `group` flag allows aggregates"""

    def __init__(self, rng: random.Random):
        super().__init__(rng)
        self.group = False  # aggregates allowed here
        self.keys: list[str] = []  # GROUP BY keys usable outside aggregates

    # values, with functions ----------------------------------------------------------------

    def int_(self, d: int) -> str:
        if self.group and self.chance(0.5):
            return self.agg_int(d)
        if d <= 0 or self.chance(0.35):
            return super().int_(d) if not self.group else self.key("int")
        d -= 1
        t, i, arr = (
            (lambda: self.text(d)),
            (lambda: self.int_(d)),
            (lambda: self.arr(d)),
        )
        return self.pick(
            lambda: f"length({t()})",
            lambda: f"char_length({t()})",
            lambda: f"strpos({t()}, {t()})",
            lambda: f"position({t()} IN {t()})",
            lambda: f"ascii({t()})",
            lambda: f"abs({i()})",
            lambda: f"sign({i()})",
            lambda: f"gcd({i()}, {i()})",
            lambda: f"round({i()}::numeric / 3, 1)::int",
            lambda: f"ceil({i()}::numeric / 2)::int",
            lambda: f"cardinality({arr()})",
            lambda: f"array_length({arr()}, 1)",
            lambda: f"array_position({arr()}, {i()})",
            lambda: f"num_nulls({i()}, {t()})",
            lambda: f"num_nonnulls({i()}, {i()}, {t()})",
            lambda: f"num_nulls(VARIADIC {arr()})",
            lambda: f"{self.pick('GREATEST', 'LEAST')}({i()}, {i()})",
            lambda: (
                f"extract({self.pick('year', 'month', 'epoch', 'dow')} FROM {self.ts()})::int"
            ),
            lambda: (
                f"date_part('{self.pick('year', 'day', 'decade')}', {self.ts()})::int"
            ),
            lambda: f"regexp_count({t()}, 'a')",
            lambda: f"fx.strict_id({i()})",
            lambda: f"fx.maybe({i()})",
            lambda: f"fx.lenient({i()})",
            lambda: f"fx.vol({i()})",
            lambda: f"fx.packed({i()}, {i()}, {i()})",
            lambda: f"fx.packed({i()}, VARIADIC {arr()})",
            lambda: "(SELECT v FROM fx.one())",
            lambda: "((j) ->> 'k')::int".replace("j", self.json(d)),
            lambda: f"jsonb_array_length({self.json_array(d)})",
            lambda: self.sub(
                lambda s, tb: (
                    f"(SELECT {self.pick('count(*)', f'count({s}.a)')} FROM {tb} {s} WHERE {self.bool_(d)})"
                )
            ),
            lambda: self.sub(
                lambda s, tb: (
                    f"(SELECT {self.pick('max', 'min', 'sum')}({s}.a) FROM {tb} {s} WHERE {self.bool_(d)})"
                )
            ),
            lambda: self.sub(
                lambda s, tb: (
                    f"(SELECT coalesce(sum({s}.a), 0) FROM {tb} {s} WHERE {self.bool_(d)})"
                )
            ),
            lambda: self.sub(
                lambda s, tb: (
                    f"(SELECT count(*) FROM {tb} {s} WHERE {self.bool_(d)} HAVING count(*) > 1)"
                )
            ),
            lambda: self.sub(
                lambda s, tb: f"(SELECT count(*) FROM {tb} {s} GROUP BY {s}.a LIMIT 1)"
            ),
            lambda: self.sub(
                lambda s, tb: f"(SELECT max({self.outer_int()}) FROM {tb} {s})"
            ),
        )()

    def outer_int(self) -> str:
        """an int of the enclosing query, inside a subquery: an outer-level aggregate"""
        found = [
            f"{a}.{c}"
            for a, tb in self.scope[:-1]
            for c in ("a", "b")
            if tb in ("t1", "t2")
        ]
        return self.r.choice(found) if found else "1"

    def text(self, d: int) -> str:
        if self.group and self.chance(0.3):
            return self.agg_text(d)
        if d <= 0 or self.chance(0.35):
            return super().text(d) if not self.group else self.key("text")
        d -= 1
        t, i = (lambda: self.text(d)), (lambda: self.int_(d))
        return self.pick(
            lambda: f"lower({t()})",
            lambda: f"upper({t()})",
            lambda: f"initcap({t()})",
            lambda: f"trim({t()})",
            lambda: f"btrim({t()}, 'a')",
            lambda: f"left({t()}, {i()})",
            lambda: f"right({t()}, 2)",
            lambda: f"lpad({t()}, 3, 'x')",
            lambda: f"repeat({t()}, 2)",
            lambda: f"replace({t()}, 'a', {t()})",
            lambda: f"split_part({t()}, 'a', 2)",
            lambda: f"substr({t()}, {i()})",
            lambda: f"substring({t()} FROM 1 FOR 2)",
            lambda: f"substring({t()}, 'b+')",
            lambda: f"regexp_replace({t()}, 'a', 'b')",
            lambda: f"regexp_substr({t()}, 'a')",
            lambda: f"md5({t()})",
            lambda: f"reverse({t()})",
            lambda: f"concat({t()}, {i()}, {t()})",
            lambda: f"concat_ws({self.pick(repr(','), t())}, {t()}, {i()})",
            lambda: f"format('%s-%s', {t()}, {i()})",
            lambda: f"format({t()}, {i()})",
            lambda: (
                f"concat(VARIADIC {self.pick('ARRAY[' + t() + ', ' + t() + ']', 'NULL::text[]')})"
            ),
            lambda: f"quote_nullable({t()})",
            lambda: f"quote_literal({t()})",
            lambda: f"to_char({i()}, '999')",
            lambda: f"to_char({self.ts()}, 'YYYY')",
            lambda: f"array_to_string({self.arr(d)}, ',')",
            lambda: f"array_to_string({self.arr(d)}, {t()}, '*')",
            lambda: f"pg_typeof({i()})::text",
            lambda: f"{self.json(d)} ->> 'k'",
            lambda: f"{self.json(d)} #>> '{{k}}'",
            lambda: f"jsonb_typeof({self.json(d)})",
            lambda: "current_user::text",
            lambda: f"current_setting('{self.pick('timezone', 'nope')}', true)",
            lambda: self.sub(
                lambda s, tb: (
                    f"(SELECT string_agg({s}.c, ',') FROM t2 {s} WHERE {self.bool_(d)})"
                    if tb == "t2"
                    else "'q'"
                )
            ),
            lambda: self.sub(
                lambda s, tb: (
                    f"(SELECT max({s}.c) FROM t2 {s})" if tb == "t2" else "'r'"
                )
            ),
        )()

    def bool_(self, d: int) -> str:
        if d <= 0 or self.chance(0.5):
            if self.group and self.chance(0.4):
                return self.agg_bool(d)
            if self.group:
                k = self.key("int")
                return self.pick(
                    f"{k} IS NOT NULL", f"{k} > 0", "true", f"{self.key('text')} = 'a'"
                )
            return super().bool_(d)
        d -= 1
        t, i = (lambda: self.text(d)), (lambda: self.int_(d))
        return self.pick(
            lambda: f"{t()} LIKE 'a%'",
            lambda: f"lower({t()}) = {t()}",
            lambda: f"length({t()}) > {i()}",
            lambda: f"starts_with({t()}, 'a')",
            lambda: f"regexp_like({t()}, 'a')",
            lambda: f"{t()} ~ 'b'",
            lambda: f"{i()} = ANY({self.arr(d)})",
            lambda: f"({i()}) IS {self.pick('', 'NOT ')}NULL",
            lambda: f"({t()}) IS {self.pick('', 'NOT ')}NULL",
            lambda: f"{self.json(d)} ? 'k'",
            lambda: f"{self.json(d)} @> '{{\"k\": 1}}'",
            lambda: f"isfinite({self.ts()})",
            lambda: self.sub(
                lambda s, tb: (
                    f"EXISTS (SELECT count(*) FROM {tb} {s} WHERE {self.bool_(d)})"
                )
            ),
            lambda: self.sub(
                lambda s, tb: f"{i()} IN (SELECT max({s}.a) FROM {tb} {s})"
            ),
            lambda: f"NOT ({self.bool_(d)})",
            lambda: f"({self.bool_(d)} {self.pick('AND', 'OR')} {self.bool_(d)})",
        )()

    def arr(self, d: int) -> str:
        if d <= 0 or self.chance(0.4):
            return self.col("arr") or self.pick(
                "'{}'::int[]", "'{1,NULL}'::int[]", "NULL::int[]", "ARRAY[1, 2]"
            )
        d -= 1
        a, i = (lambda: self.arr(d)), (lambda: self.int_(d))
        return self.pick(
            lambda: f"array_append({a()}, {i()})",
            lambda: f"array_prepend({i()}, {a()})",
            lambda: f"array_cat({a()}, {a()})",
            lambda: f"array_remove({a()}, {i()})",
            lambda: f"array_replace({a()}, {i()}, {i()})",
            lambda: f"ARRAY[{i()}, {i()}]",
            lambda: (
                f"string_to_array({self.text(d)}, ',')::int[]"
                if self.chance(0.1)
                else "ARRAY[3]"
            ),
        )()

    def json(self, d: int) -> str:
        i, t = (lambda: self.int_(max(d - 1, 0))), (lambda: self.text(max(d - 1, 0)))
        return self.pick(
            lambda: f"jsonb_build_object('k', {i()})",
            lambda: f"jsonb_build_object('k', {t()}, 'j', {i()})",
            lambda: f"to_jsonb({i()})",
            lambda: f"to_jsonb({t()})",
            lambda: f"jsonb_strip_nulls(jsonb_build_object('k', {i()}))",
            lambda: "'{}'::jsonb",
            lambda: "'{\"k\": null}'::jsonb",
            lambda: "NULL::jsonb",
            lambda: f"jsonb_set('{{\"k\": 1}}'::jsonb, '{{k}}', to_jsonb({i()}))",
        )()

    def json_array(self, d: int) -> str:
        i = lambda: self.int_(max(d - 1, 0))
        return self.pick(
            lambda: f"to_jsonb({self.arr(d)})",
            lambda: f"jsonb_build_array({i()}, {i()})",
            lambda: "'[]'::jsonb",
            lambda: "'[null, 1]'::jsonb",
            lambda: "NULL::jsonb",
        )()

    def ts(self) -> str:
        return (
            self.pick(
                "t1.ts",
                "now()",
                "'infinity'::timestamptz",
                "'2024-02-29'::timestamptz",
                "NULL::timestamptz",
            )
            if ("t1", "t1") in self.scope
            else self.pick(
                "now()",
                "'infinity'::timestamptz",
                "'-infinity'::timestamptz",
                "'2024-02-29'::timestamptz",
            )
        )

    # aggregates ----------------------------------------------------------------------------

    def key(self, kind: str) -> str:
        """outside an aggregate of a grouped SELECT: a GROUP BY key or a constant"""
        found = [k for k in self.keys if k.endswith(("c", "d")) == (kind == "text")]
        if found and self.chance(0.7):
            return self.r.choice(found)
        return (
            self.pick("1", "NULL::int")
            if kind == "int"
            else self.pick("'a'", "NULL::text")
        )

    def inside(self, gen: Callable[[int], str], d: int) -> str:
        """an argument of an aggregate: per row, no aggregate inside"""
        saved = self.group
        self.group = False
        try:
            return gen(d)
        finally:
            self.group = saved

    def filter_(self, d: int) -> str:
        return (
            f" FILTER (WHERE {self.inside(self.bool_, d)})" if self.chance(0.25) else ""
        )

    def agg_int(self, d: int) -> str:
        arg = self.inside(self.int_, max(d - 1, 0))
        f = self.pick(*AGGS_INT)
        call = self.pick(
            lambda: f"{f}({arg}){self.filter_(d)}",
            lambda: f"count(*){self.filter_(d)}",
            lambda: f"count(DISTINCT {arg})",
            lambda: f"coalesce({f}({arg}), 0)",
            lambda: f"percentile_disc(0.5) WITHIN GROUP (ORDER BY {arg})",
            lambda: f"mode() WITHIN GROUP (ORDER BY {arg})",
            lambda: f"rank({arg}) WITHIN GROUP (ORDER BY {arg})",
            lambda: f"cardinality(array_agg({arg}){self.filter_(d)})",
            lambda: f"jsonb_array_length(jsonb_agg({arg}))",
            lambda: f"(max({arg}) - min({arg}))",
            lambda: f"regr_count({arg}, {arg})",
            lambda: f"bit_and({arg})",
        )()
        return call if "stddev" not in call and "avg" not in call else f"({call})::int"

    def agg_text(self, d: int) -> str:
        arg = self.inside(self.text, max(d - 1, 0))
        return self.pick(
            lambda: (
                f"string_agg({arg}, {self.pick(repr(','), 'NULL::text')}){self.filter_(d)}"
            ),
            lambda: f"string_agg({arg}, ',' ORDER BY {arg})",
            lambda: f"max({arg})",
            lambda: f"min({arg}){self.filter_(d)}",
            lambda: f"array_agg({arg})::text",
            lambda: f"json_agg({arg})::text",
            lambda: f"jsonb_agg({arg}){self.filter_(d)}::text",
            lambda: f"coalesce(string_agg({arg}, ','), '')",
            lambda: f"json_object_agg('k', {arg})::text",
        )()

    def agg_bool(self, d: int) -> str:
        arg = self.inside(self.bool_, max(d - 1, 0))
        return self.pick(
            lambda: f"bool_and({arg})",
            lambda: f"bool_or({arg}){self.filter_(d)}",
            lambda: f"every({arg})",
            lambda: f"count(*) > {self.pick(0, 1)}",
            lambda: f"max({self.inside(self.int_, 0)}) IS NOT NULL",
            lambda: f"sum({self.inside(self.int_, 0)}) > 0",
        )()

    # queries -------------------------------------------------------------------------------

    def columns(self, d: int, n: int) -> str:
        kinds = [
            self.pick(self.int_, self.text, self.bool_, self.int_) for _ in range(n)
        ]
        return ", ".join(f"{k(d)} AS c{i}" for i, k in enumerate(kinds))

    def query(self) -> str:
        shape = self.pick(
            "scalar",
            "scalar",
            "group",
            "group",
            "plain",
            "plain",
            "from",
            "from",
            "srf",
            "srf_beside",
            "lateral",
            "view",
        )
        self.group, self.keys = False, []
        d = self.pick(1, 1, 2, 2, 3)
        if shape == "scalar":
            self.scope = [("t1", "t1")] + ([("t2", "t2")] if self.chance(0.3) else [])
            frm = (
                "t1"
                if len(self.scope) == 1
                else self.pick("t1 LEFT JOIN t2 ON t1.id = t2.id", "t1, t2")
            )
            w = f" WHERE {self.bool_(d)}" if self.chance(0.6) else ""
            return f"SELECT {self.columns(d, self.r.randint(1, 4))} FROM {frm}{w}"
        if shape in ("group", "plain"):
            self.scope = [("t1", "t1")] + ([("t2", "t2")] if self.chance(0.25) else [])
            frm = "t1" if len(self.scope) == 1 else "t1 LEFT JOIN t2 ON t1.id = t2.id"
            w = f" WHERE {self.bool_(d)}" if self.chance(0.5) else ""
            if shape == "group":
                self.keys = self.r.sample(
                    ["t1.a", "t1.b", "t1.c", "t1.d"], self.r.randint(1, 2)
                )
            self.group = True
            cols = ", ".join(
                [
                    *(f"{k} AS k{i}" for i, k in enumerate(self.keys)),
                    self.columns(d, self.r.randint(1, 3)),
                ]
            )
            having = f" HAVING {self.bool_(d)}" if self.chance(0.35) else ""
            by = f" GROUP BY {', '.join(self.keys)}" if self.keys else ""
            self.group = False
            return f"SELECT {cols} FROM {frm}{w}{by}{having}"
        if shape == "from":
            self.scope = [("t1", "t1")]
            item, cols = self.from_item(d)
            self.scope = [("t1", "t1")]
            join = self.pick(", ", " CROSS JOIN LATERAL ", " LEFT JOIN LATERAL ")
            on = (
                f" ON {self.pick('true', 'f.' + cols[0] + ' IS NOT NULL', 't1.a = 1')}"
                if "LEFT" in join
                else ""
            )
            sel = ", ".join(
                [
                    *(f"f.{c}" for c in cols),
                    self.columns(max(d - 1, 0), self.r.randint(0, 2)) or "t1.id",
                ]
            )
            w = (
                f" WHERE {self.pick('f.' + cols[0] + ' IS NULL', 'f.' + cols[0] + ' IS NOT NULL', self.bool_(1))}"
                if self.chance(0.4)
                else ""
            )
            if self.chance(0.2):  # aggregate over the function's rows
                return f"SELECT t1.id, count(f.{cols[0]}) AS n, max(f.{cols[0]})::text AS m FROM t1{join}{item}{on}{w} GROUP BY t1.id"
            return f"SELECT {sel.strip(', ')} FROM t1{join}{item}{on}{w}"
        if shape == "srf":
            self.scope = [("t1", "t1")]
            srf = self.pick(
                lambda: f"unnest({self.arr(d)})",
                lambda: f"generate_series(1, {self.int_(1)})",
                lambda: f"jsonb_array_elements({self.json_array(1)})",
                lambda: f"jsonb_array_elements_text({self.json_array(1)})",
                lambda: f"jsonb_object_keys({self.json(1)})",
                lambda: f"regexp_split_to_table({self.text(1)}, 'a')",
                lambda: f"fx.series({self.int_(1)})",
                lambda: "unnest(array_agg(t1.a))",
            )()
            more = (
                f", {self.pick('unnest(ARRAY[1, 2, 3])', 'generate_series(1, 2)', 't1.arr')} AS c2"
                if self.chance(0.3)
                else ""
            )
            args = self.columns(max(d - 1, 0), self.r.randint(0, 2))
            if "array_agg" in srf:
                return f"SELECT {srf} AS c0, count(*) AS c1 FROM t1"
            return f"SELECT {srf} AS c0{', ' + args if args else ''}{more} FROM t1"
        if shape == "srf_beside":
            return self.srf_beside()
        if shape == "lateral":
            self.scope = [("t1", "t1"), ("l", "t2")]
            agg = self.pick(
                "count(*)",
                "count(l.a)",
                "max(l.a)",
                "coalesce(sum(l.a), 0)",
                "bool_or(l.a > 0)::int",
            )
            w = self.pick("l.id = t1.id", "l.a = t1.a", "true", self.bool_(1))
            self.scope = [("t1", "t1")]
            join = self.pick("LEFT JOIN LATERAL", "CROSS JOIN LATERAL", "LEFT JOIN")
            if join == "LEFT JOIN":
                w = "true"
            on = (
                f" ON {self.pick('true', 'x.n > 0', 't1.a = 1')}"
                if "LEFT" in join
                else ""
            )
            having = " HAVING count(*) > 0" if self.chance(0.15) else ""
            return f"SELECT t1.id, x.n FROM t1 {join} (SELECT {agg} AS n FROM t2 l WHERE {w}{having}) x{on}"
        # a view over aggregates, through the engine's view path
        return self.pick(
            "SELECT v1.id, v1.a FROM v1",
            f"SELECT count(*) AS n, max(v1.a) AS m FROM v1 WHERE {self.pick('v1.a > 0', 'true')}",
        )

    def srf_beside(self) -> str:
        """
        a set-returning call on t1.arr beside what reads other rows: a window function
        reads them before the call runs, an aggregate too; a GROUP BY or window key's call
        runs before the Agg or the window; calls side by side give a row while one has
        some. Random rows put a NULL arr beside a filled one
        """
        self.scope = [("t1", "t1")]
        call = self.pick(
            "unnest(t1.arr)",
            "generate_subscripts(t1.arr, 1)",
            "generate_series(1, array_length(t1.arr, 1))",
            "unnest(t1.arr)::text",
        )
        window = self.pick(
            "lag(t1.arr, 1, '{}'::int[]) OVER (ORDER BY t1.id)",
            "lead(t1.a, 1, 0) OVER (ORDER BY t1.id)",
            "first_value(t1.arr) OVER (ORDER BY t1.id)",
            "last_value(t1.c) OVER (ORDER BY t1.id ROWS BETWEEN UNBOUNDED PRECEDING"
            " AND UNBOUNDED FOLLOWING)",
            "nth_value(t1.arr, 2) OVER (ORDER BY t1.id ROWS BETWEEN UNBOUNDED PRECEDING"
            " AND UNBOUNDED FOLLOWING)",
            "max(t1.a) OVER ()",
            "count(t1.arr) OVER ()",
        )
        where = f" WHERE {self.bool_(1)}" if self.chance(0.3) else ""
        kind = self.pick("window", "group", "group_by_call", "aggregate", "key", "two")
        if kind == "window":
            return f"SELECT t1.arr, {call} AS c0, {window} AS c1 FROM t1{where}"
        if kind == "group":
            over = (
                ", lag(t1.arr, 1, '{}'::int[]) OVER (ORDER BY t1.arr NULLS FIRST) AS c2"
                if self.chance(0.5)
                else ""
            )
            agg = self.pick("max(t1.a)", "count(*)", "min(t1.c)")
            return f"SELECT t1.arr, {call} AS c0, {agg} AS c1{over} FROM t1{where} GROUP BY t1.arr"
        if kind == "group_by_call":
            return f"SELECT {call} AS c0, count(*) AS c1, max(t1.a) AS c2 FROM t1{where} GROUP BY 1"
        if kind == "aggregate":
            return (
                "SELECT unnest(array_agg(t1.a)) AS c0, max(t1.c) AS c1,"
                f" lag(max(t1.a), 1, 0) OVER () AS c2 FROM t1{where}"
            )
        if kind == "key":
            key = self.pick("PARTITION BY", "ORDER BY")
            return (
                f"SELECT t1.arr, t1.a, lag(t1.a, 1, 0) OVER ({key} {call}) AS c0,"
                f" rank() OVER ({key} {call}) AS c1 FROM t1{where}"
            )
        # two calls side by side, on the same array or not
        other = self.pick(
            "unnest(t1.arr)",
            "generate_subscripts(t1.arr, 1)",
            "generate_series(1, t1.a % 3)",
            "unnest(ARRAY[1, NULL])",
        )
        return f"SELECT t1.arr, t1.a, {call} AS c0, {other} AS c1 FROM t1{where}"

    def from_item(self, d: int) -> tuple[str, list[str]]:
        """a function in FROM, aliased f, and its column names"""
        i, t = (lambda: self.int_(max(d - 1, 0))), (lambda: self.text(max(d - 1, 0)))
        ordinality = self.chance(0.3)
        w = " WITH ORDINALITY" if ordinality else ""
        options = [
            (
                lambda: (
                    f"unnest({self.arr(d)}){w} AS f{'(x, n)' if ordinality else '(x)'}"
                ),
                ["x"] + (["n"] if ordinality else []),
            ),
            (
                lambda: f"unnest({self.arr(d)}){w} AS f",
                ["f"] + (["ordinality"] if ordinality else []),
            ),
            (
                lambda: (
                    f"generate_series(1, {i()}){w} AS f(x{', n' if ordinality else ''})"
                ),
                ["x"] + (["n"] if ordinality else []),
            ),
            (lambda: f"generate_series({i()}, {i()}) AS f", ["f"]),
            (lambda: f"jsonb_each({self.json(d)}) AS f", ["key", "value"]),
            (lambda: f"jsonb_each_text({self.json(d)}) AS f(k, v)", ["k", "v"]),
            (lambda: f"jsonb_array_elements({self.json_array(d)}) AS f", ["value"]),
            (
                lambda: f"jsonb_array_elements_text({self.json_array(d)}){w} AS f",
                ["value"] + (["ordinality"] if ordinality else []),
            ),
            (lambda: f"jsonb_object_keys({self.json(d)}) AS f", ["f"]),
            (lambda: f"regexp_split_to_table({t()}, 'a') AS f(x)", ["x"]),
            (lambda: f"string_to_table({t()}, 'a', 'b') AS f", ["f"]),
            (lambda: f"lower({t()}) AS f", ["f"]),
            (lambda: f"fx.series({i()}) AS f", ["f"]),
            (lambda: f"fx.pairs({i()}) AS f", ["k", "v"]),
            (lambda: "fx.one() AS f", ["v"]),
            (
                lambda: (
                    f"jsonb_to_recordset(jsonb_build_array(jsonb_build_object('a', {i()}))) AS f(a int, b text)"
                ),
                ["a", "b"],
            ),
            (lambda: f"unnest({self.arr(d)}, ARRAY['x', NULL]) AS f(x, y)", ["x", "y"]),
        ]
        make, cols = self.r.choice(options)
        return make(), cols
