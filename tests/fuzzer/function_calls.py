"""Queries built around typed calls of pg_catalog's and ext's functions."""

from __future__ import annotations

import random
import re
from collections import defaultdict
from pathlib import Path
from typing import TYPE_CHECKING, Any

from support.corpus import statements

from . import values

if TYPE_CHECKING:
    from support.db import Db

NEEDS_DB = True
PATHS = {
    "generate": ("ext",),
    "generate_udf": ("ext",),
    "generate_shadow": ("ext", "ext_shadow"),
    "generate_shadow_first": ("ext", "ext_shadow", "pg_catalog"),
}
COMMON = {
    "min",
    "array_position",
    "split_part",
    "nth_value",
    "to_jsonb",
    "sqrt",
    "concat",
    "stddev",
    "unnest",
    "quote_nullable",
    "string_to_table",
    "jsonb_array_elements_text",
    "random",
    "num_nulls",
    "to_char",
    "row_to_json",
    "current_setting",
    "substr",
    "pg_get_keywords",
    "width_bucket",
    "date_trunc",
    "max",
    "substring",
    "jsonb_array_length",
    "jsonb_strip_nulls",
    "jsonb_build_object",
    "set_config",
    "initcap",
    "make_interval",
    "pg_typeof",
    "json_build_object",
    "avg",
    "lpad",
    "count",
    "bit",
    "isfinite",
    "jsonb_contains",
    "gen_random_uuid",
    "concat_ws",
    "upper",
    "abs",
    "mod",
    "like",
    "jsonb_each",
    "to_tsvector",
    "date_part",
    "string_agg",
    "array_prepend",
    "row_number",
    "to_tsquery",
    "array_append",
    "left",
    "scale",
    "rank",
    "md5",
    "char_length",
    "replace",
    "string_to_array",
    "system",
    "ceil",
    "clock_timestamp",
    "array_cat",
    "lag",
    "make_date",
    "jsonb_object_keys",
    "now",
    "quote_ident",
    "jsonb_to_recordset",
    "sum",
    "regexp_substr",
    "generate_series",
    "format",
    "char",
    "jsonb_agg",
    "last_value",
    "round",
    "strpos",
    "jsonb_populate_record",
    "trim_scale",
    "jsonb_array_elements",
    "var_pop",
    "cardinality",
    "json_typeof",
    "varchar",
    "starts_with",
    "json_build_array",
    "percentile_cont",
    "jsonb_set",
    "jsonb_build_array",
    "mode",
    "jsonb_path_query",
    "array_remove",
    "array_to_string",
    "json_object_agg",
    "position",
    "power",
    "jsonb_typeof",
    "host",
    "bool_or",
    "overlaps",
    "array_agg",
    "right",
    "bool_and",
    "corr",
    "json_agg",
    "json_extract_path",
    "floor",
    "regexp_like",
    "regr_count",
    "jsonb_delete",
    "array_length",
    "regexp_split_to_table",
    "length",
    "lead",
    "jsonb_each_text",
    "numeric",
    "first_value",
    "div",
    "num_nonnulls",
    "extract",
    "age",
    "regexp_replace",
    "lower",
    "jsonb_agg_strict",
}

T = [  # name, PostgreSQL type, nullable
    ("id", "integer", False),
    ("g", "integer", True),
    ("i", "integer", True),
    ("i2", "integer", False),
    ("big", "bigint", True),
    ("n", "numeric", True),
    ("f", "double precision", True),
    ("s", "text", True),
    ("s2", "text", False),
    ("b", "boolean", True),
    ("d", "date", True),
    ("ts", "timestamp without time zone", True),
    ("tz", "timestamp with time zone", True),
    ("iv", "interval", True),
    ("jb", "jsonb", True),
    ("js", "json", True),
    ("ai", "integer[]", True),
    ("at", "text[]", True),
    ("r", "int4range", True),
    ("nr", "numrange", False),
    ("by", "bytea", True),
]
U = [
    ("id", "integer", False),
    ("i", "integer", True),
    ("s", "text", True),
    ("jb", "jsonb", True),
]
TABLES = {"t": T, "u": U}

# implicit casts PostgreSQL applies to a column passed where another type is declared
IMPLICIT = {
    "integer": {"bigint", "numeric", "double precision", "real"},
    "bigint": {"numeric", "double precision"},
    "numeric": {"double precision"},
    "date": {"timestamp without time zone", "timestamp with time zone"},
    "timestamp without time zone": {"timestamp with time zone"},
}

SUPPORTED = set(values.POOLS) | {
    "integer[]",
    "text[]",
    "numeric[]",
    "double precision[]",
    "boolean[]",
    "date[]",
    "jsonb[]",
    "bigint[]",
    "int4range",
    "int8range",
    "numrange",
    "daterange",
    "tsrange",
    "tstzrange",
    "int4multirange",
    "int8multirange",
    "nummultirange",
    "datemultirange",
    "tsmultirange",
    "tstzmultirange",
    "character varying",
    "uuid",
    "ext.pair",
}
SUPPORTED -= {
    "record",
    "pz.mood",
    "tid",
    "pg_lsn",
    "xid",
    "xid8",
    "oid",
    "path",
    "lseg",
    "macaddr8",
}
EXTRA_POOLS = {
    "character varying": ["''", "'a'", "'abc'", "'a,b'"],
    "uuid": [
        "'00000000-0000-0000-0000-000000000000'",
        "'a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11'",
    ],
    "ext.pair": ["ROW(1, 'a')", "ROW(NULL, NULL)"],
}
ELEMENTS = [
    "integer",
    "text",
    "numeric",
    "boolean",
    "date",
    "jsonb",
    "bigint",
    "double precision",
]
RANGE_OF = {
    "integer": "int4range",
    "bigint": "int8range",
    "numeric": "numrange",
    "date": "daterange",
    "timestamp without time zone": "tsrange",
    "timestamp with time zone": "tstzrange",
}

SKIP_NAME = re.compile(
    r"^(pg_|binary_upgrade|lo_|txid|set_config|setseed|nextval|currval|setval|lastval|dblink|satisfies_hash|brin_|gin_|"
    r"gtsvector|ts_|plainto|phraseto|websearch|to_tsquery|querytree|numnode|xpath|xml|query_to|table_to|schema_to|"
    r"database_to|cursor_to|has_|row_security|current_setting|now$|make_timestamptz|timezone|age$|"
    r"inet_client|inet_server|version|current_query|parse_ident$)"
    r"|(_in|_out|_recv|_send|_support|sel|_accum|_combine|serialize|_finalfn|_transfn|_typmod_in|_typmod_out|"
    r"_eq_image|cmp|_hash|hash|_larger|_smaller|_avg_accum|_sortsupport|_inv|_trans|_final)$"
)
VOLATILE_OK = {
    "random",
    "random_normal",
    "clock_timestamp",
    "timeofday",
    "gen_random_uuid",
    "array_shuffle",
    "array_sample",
}
TRAPS = {
    "array_position",
    "array_length",
    "array_lower",
    "array_upper",
    "array_ndims",
    "array_dims",
    "regexp_match",
    "regexp_substr",
    "substring",
    "jsonb_extract_path",
    "jsonb_extract_path_text",
    "json_extract_path_text",
    "to_char",
    "date_part",
    "scale",
    "min_scale",
    "jsonb_path_query_first",
    "jsonb_path_exists",
    "jsonb_path_match",
    "isempty",
    "lower_inc",
    "upper_inf",
    "range_merge",
    "width_bucket",
    "split_part",
    "nullif",
    "to_number",
    "jsonb_object_field",
    "jsonb_object_field_text",
    "json_object_field_text",
    "array_fill",
    "string_to_array",
    "regexp_instr",
    "regexp_count",
    "to_regclass",
    "to_regtype",
    "chr",
    "substr",
    "trim_scale",
    "date_trunc",
    "array_to_string",
    "jsonb_array_element",
    "jsonb_array_element_text",
    "lower",
    "upper",
    "regexp_like",
}


# ------------------------------------------------------------------ signatures from pg_proc
class Sig:
    __slots__ = (
        "aggkind",
        "argnames",
        "args",
        "kind",
        "name",
        "ndefaults",
        "ndirect",
        "ret",
        "retset",
        "schema",
        "strict",
        "variadic",
        "volatility",
    )

    def __init__(self, row: tuple[Any, ...]) -> None:
        (
            self.name,
            self.schema,
            self.kind,
            self.args,
            self.argnames,
            self.variadic,
            self.ndefaults,
            self.ret,
            self.retset,
            self.strict,
            self.volatility,
            self.aggkind,
            self.ndirect,
        ) = row
        self.args = list(self.args or [])
        self.argnames = list(self.argnames or [])

    @property
    def builtin(self):
        return self.schema == "pg_catalog"


def load_sigs(db: Db) -> list[Sig]:
    rows = db.fetch(statements(Path(__file__).with_name("catalog.sql"))["signatures"])
    out = []
    for row in rows:
        names, modes = row[4], row[5]
        if names is not None:
            modes = modes or ["i"] * len(names)
            names = [nm for nm, md in zip(names, modes) if md in ("i", "b", "v")]
        out.append(Sig(tuple(row[:4]) + (names,) + tuple(row[6:])))
    return out


def concrete_ok(t: str) -> bool:
    base = t.removesuffix("[]")
    return (
        t in SUPPORTED
        or base in values.POLY1 | values.POLY2 | {'"any"'}
        or (t.endswith("[]") and base in ELEMENTS)
    )


def usable(s: Sig) -> bool:
    if not s.builtin:
        return True
    if SKIP_NAME.search(s.name) and s.name not in COMMON and s.name not in TRAPS:
        return False
    if s.volatility == "v" and s.name not in VOLATILE_OK:
        return False
    if not all(concrete_ok(t) for t in s.args) or not (
        concrete_ok(s.ret) or s.ret in ("record", "void") and s.retset
    ):
        return s.kind in ("a", "w") or s.retset or s.name == "ntile"
    return True


# ------------------------------------------------------------------ the generator
class Gen:
    def __init__(self, rng: random.Random, sigs: list[Sig], user: bool) -> None:
        self.rng = rng
        self.user = user  # may call user functions
        sigs = [s for s in sigs if usable(s) and (user or s.builtin)]
        self.scalar = [s for s in sigs if s.kind == "f" and not s.retset]
        self.aggregates = [s for s in sigs if s.kind == "a"]
        self.windows = [s for s in sigs if s.kind == "w"]
        self.srfs = [s for s in sigs if s.kind == "f" and s.retset]
        self.by_name = defaultdict(list)
        for s in self.scalar:
            self.by_name[s.name].append(s)
        self.by_ret = defaultdict(list)
        for s in self.scalar:
            if s.ret in SUPPORTED and not any(
                a in values.POLY1 | values.POLY2 | {'"any"'} for a in s.args
            ):
                self.by_ret[s.ret].append(s)
        # sorted: a set of strings iterates in a per-process order (hash randomization), and
        # rng.choice over it would draw other names for the same --seed
        self.table_names = [n for n in sorted(COMMON) if n in self.by_name]
        self.trap_names = [n for n in sorted(TRAPS) if n in self.by_name]
        self.other_names = [
            n for n in self.by_name if n not in COMMON and n not in TRAPS
        ]
        self.user_names = sorted({s.name for s in self.scalar if not s.builtin})
        self.scope = []  # (alias, column, type, nullable) visible to expressions

    # ---- values
    def literal(self, t: str) -> str:
        r = self.rng
        if t in EXTRA_POOLS:
            v = r.choice(EXTRA_POOLS[t])
            return v if t == "ext.pair" else f"({v})::{t}"
        if t.endswith("[]"):
            base = t[:-2]
            if base not in values.POOLS:
                return f"'{{}}'::{t}"
            return values.array_of(r, base)
        return values.value(r, t)

    def column(self, t: str) -> str | None:
        fits = [
            (a, c) for a, c, ct, _ in self.scope if ct == t or t in IMPLICIT.get(ct, ())
        ]
        return "{}.{}".format(*self.rng.choice(fits)) if fits else None

    def expr(self, t: str, depth: int = 1) -> str:
        """An expression of type t."""
        r = self.rng
        x = r.random()
        col = self.column(t)
        if col is not None and x < 0.55:
            return col
        if x < 0.72:
            return self.literal(t)
        if x < 0.78:
            return "NULL" if t == "ext.pair" else f"NULL::{t}"
        if depth > 0 and x < 0.92 and self.by_ret.get(t):
            s = r.choice(self.by_ret[t])
            c = self.call(s, depth - 1)
            if c is not None:
                return c[0]
        if x < 0.96:
            other = f" ELSE {self.expr(t, depth - 1)}" if r.random() < 0.5 else ""
            return f"CASE WHEN {self.pred(depth - 1)} THEN {self.expr(t, depth - 1)}{other} END"
        return f"COALESCE({self.expr(t, depth - 1)}, {self.literal(t)})"

    def pred(self, depth: int = 1) -> str:
        r = self.rng
        x = r.random()
        if x < 0.35:
            a, c, t, _ = r.choice(self.scope)
            return f"{a}.{c} IS {'NOT ' if r.random() < 0.5 else ''}NULL"
        if x < 0.6:
            t = r.choice(["integer", "text", "numeric", "date"])
            op = r.choice(["=", "<>", "<", ">=", "IS DISTINCT FROM"])
            return f"{self.expr(t, depth)} {op} {self.expr(t, depth)}"
        if x < 0.75 and depth > 0:
            return f"({self.pred(depth - 1)} {r.choice(['AND', 'OR'])} {self.pred(depth - 1)})"
        if x < 0.85:
            return f"NOT ({self.pred(depth - 1)})"
        if x < 0.95 and depth > 0:
            c = self.call_named(r.choice(self.table_names + self.trap_names), depth - 1)
            if c is not None:
                return f"{c[0]} IS {'NOT ' if r.random() < 0.6 else ''}NULL"
        return self.expr("boolean", depth)

    # ---- calls
    def instantiate(self, types_: list[str]):
        used = set(types_)
        if used & {"anyrange", "anymultirange"}:
            t1 = self.rng.choice(list(RANGE_OF))
        else:
            t1 = self.rng.choice(ELEMENTS)
        t2 = (
            self.rng.choice(list(RANGE_OF))
            if used & {"anycompatiblerange", "anycompatiblemultirange"}
            else (t1 if self.rng.random() < 0.7 else self.rng.choice(ELEMENTS))
        )
        m = {
            "anyelement": t1,
            "anynonarray": t1,
            "anyarray": t1 + "[]",
            "anyrange": RANGE_OF.get(t1, "int4range"),
            "anymultirange": RANGE_OF.get(t1, "int4range").replace(
                "range", "multirange"
            ),
            "anycompatible": t2,
            "anycompatiblenonarray": t2,
            "anycompatiblearray": t2 + "[]",
            "anycompatiblerange": RANGE_OF.get(t2, "int4range"),
            "anycompatiblemultirange": RANGE_OF.get(t2, "int4range").replace(
                "range", "multirange"
            ),
        }
        return [
            m.get(t)
            or (
                self.rng.choice(ELEMENTS + ["integer[]", "text[]", "int4range"])
                if t == '"any"'
                else t
            )
            for t in types_
        ]

    def arg_list(self, s: Sig, depth: int):
        """Arguments of a call to s: (list of SQL, how written) or None."""
        r = self.rng
        types_ = list(s.args)
        style = "positional"
        variadic_array = None
        if s.variadic and types_:
            last = types_.pop()
            elem = '"any"' if last == '"any"' else last.removesuffix("[]")
            if r.random() < 0.15:  # f(..., VARIADIC array)
                style = "variadic"
                inner = (
                    self.instantiate([elem])[0]
                    if elem != '"any"'
                    else r.choice(["text", "integer"])
                )
                variadic_array = (
                    self.expr(inner + "[]", 0)
                    if (inner + "[]") in SUPPORTED or inner in ELEMENTS
                    else None
                )
                if variadic_array is None:
                    return None
            else:
                types_ += [elem] * r.choice([0, 1, 2, 3] if s.args[:-1] else [1, 2, 3])
        elif s.ndefaults and r.random() < 0.5:
            types_ = types_[: len(types_) - r.randint(1, s.ndefaults)]
        concrete = self.instantiate(types_)
        if not all(
            t in SUPPORTED or t.endswith("[]") and t[:-2] in ELEMENTS for t in concrete
        ):
            return None
        parts = [self.expr(t, depth) for t in concrete]
        if variadic_array is not None:
            parts.append(f"VARIADIC {variadic_array}")
        names = s.argnames
        if (
            style == "positional"
            and not s.variadic
            and names
            and parts
            and len(names) >= len(parts)
            and all(names[: len(parts)])
            and r.random() < 0.15
        ):  # named notation for a suffix of the arguments
            k = r.randint(0, len(parts) - 1)
            parts = parts[:k] + [
                f"{names[j]} => {parts[j]}" for j in range(k, len(parts))
            ]
            style = "named"
        return parts, style

    def call(self, s: Sig, depth: int = 1) -> tuple[str, Sig] | None:
        built = self.arg_list(s, depth)
        if built is None:
            return None
        parts, style = built
        name = s.name
        if name == "position" and len(parts) == 2 and style == "positional":
            return f"position({parts[1]} IN {parts[0]})", s
        return f"{name}({', '.join(parts)})", s

    def call_named(self, name: str, depth: int = 1):
        sigs = self.by_name.get(name)
        if not sigs:
            return None
        for _ in range(4):
            c = self.call(self.rng.choice(sigs), depth)
            if c is not None:
                return c
        return None

    def scalar_call(self, depth: int = 1) -> str:
        r = self.rng
        pools = [self.table_names] * 5 + [self.trap_names] * 2 + [self.other_names] * 3
        if self.user and self.user_names:
            pools += [self.user_names] * 4
        for _ in range(6):
            c = self.call_named(r.choice(r.choice(pools)), depth)
            if c is not None:
                return c[0]
        return "lower(t.s)"

    def aggregate_call(self, depth: int = 1, filter_ok: bool = True):
        r = self.rng
        user = [a for a in self.aggregates if not a.builtin]
        for _ in range(8):
            s = (
                r.choice(user)
                if user and r.random() < 0.3
                else r.choice(self.aggregates)
            )
            if s.aggkind == "h":
                k = r.choice([1, 2])
                ts = self.instantiate(['"any"'] * k)
                if not all(t in SUPPORTED for t in ts):
                    continue
                call = (
                    f"{s.name}({', '.join(self.literal(t) if r.random() < 0.8 else f'NULL::{t}' for t in ts)}) "
                    f"WITHIN GROUP (ORDER BY {', '.join(self.expr(t, depth) for t in ts)})"
                )
            elif s.aggkind == "o":
                ts = self.instantiate(s.args)
                if not all(t in SUPPORTED or t.endswith("[]") for t in ts):
                    continue
                direct, ordered = ts[: s.ndirect], ts[s.ndirect :]
                ds = [
                    self.literal(t) if r.random() < 0.85 else f"NULL::{t}"
                    for t in direct
                ]
                if direct and direct[0] == "double precision" and r.random() < 0.7:
                    ds[0] = r.choice(["0.5", "0", "1", "0.25"])
                call = f"{s.name}({', '.join(ds)}) WITHIN GROUP (ORDER BY {', '.join(self.expr(t, depth) for t in ordered)})"
            else:
                if not s.args:
                    call = f"{s.name}(*)"
                else:
                    built = self.arg_list(s, depth)
                    if built is None or built[1] != "positional":
                        continue
                    parts = built[0]
                    if len(parts) == 1 and r.random() < 0.2:
                        parts = [f"DISTINCT {parts[0]}"]
                    elif r.random() < 0.15 and parts:
                        parts[-1] += (
                            f" ORDER BY {self.expr(r.choice(['integer', 'text']), 0)}"
                        )
                    call = f"{s.name}({', '.join(parts)})"
            if filter_ok and r.random() < 0.25:
                call += f" FILTER (WHERE {self.pred(0)})"
            return call, s
        return "count(*)", None


# ------------------------------------------------------------------ families
def select_list(cols: list[tuple[str, str]]) -> str:
    return ", ".join(f"{c} AS {a}" for a, c in cols)


def keys(g: Gen, k: int):
    """k base columns of t, nullable ones first: they carry the knowledge WHERE adds."""
    picked = g.rng.sample([c for c, _, n in T if n], k=k)
    return [(f"k{j}", f"t.{c}") for j, c in enumerate(picked)]


def f_scalar(g: Gen) -> str:
    r = g.rng
    g.scope = [("t", c, ty, n) for c, ty, n in T]
    cols = [
        (f"c{j}", g.scalar_call(depth=r.choice([0, 1, 1, 2])))
        for j in range(r.randint(1, 3))
    ]
    q = f"SELECT {select_list(cols + keys(g, 3))} FROM t"
    if r.random() < 0.5:
        q += f" WHERE {g.pred(1)}"
    return q


def f_where(g: Gen) -> str:
    """The call in WHERE: what WHERE learns about its arguments (and the call) must stay true."""
    r = g.rng
    g.scope = [("t", c, ty, n) for c, ty, n in T]
    call = g.scalar_call(depth=r.choice([0, 1]))
    test = r.choice(
        [
            f"{call} IS NOT NULL",
            f"{call} IS NULL",
            f"NOT ({call} IS NULL)",
            f"{call} IS NOT DISTINCT FROM {call}",
            f"({call} IS NOT NULL) = (t.s IS NULL)",
            f"{call} IS NOT NULL AND t.i IS NULL",
            f"{call} IS NULL OR t.s2 = ''",
            f"CASE WHEN {call} IS NULL THEN false ELSE true END",
            f"COALESCE({call} IS NOT NULL, false)",
        ]
    )
    cols = [("c0", call)] + keys(g, 4)
    return f"SELECT {select_list(cols)} FROM t WHERE {test}"


def f_nested(g: Gen) -> str:
    r = g.rng
    g.scope = [("t", c, ty, n) for c, ty, n in T]
    inner = g.scalar_call(depth=2)
    wrap = r.choice(
        [
            f"CASE WHEN {g.pred(1)} THEN {inner} END",
            f"COALESCE({inner}, {inner})",
            f"NULLIF({inner}, {inner})",
            f"({inner})::text",
            f"lower(({inner})::text)",
            f"concat({inner}, {g.scalar_call(0)})",
            f"num_nulls({inner}, {g.scalar_call(0)})",
            f"length(({inner})::text)",
            f"CASE {g.expr('integer', 0)} WHEN {g.expr('integer', 0)} THEN {inner} ELSE {inner} END",
            f"GREATEST({inner}, {inner})",
            f"quote_nullable({inner})",
            inner,
        ]
    )
    cols = [("c0", wrap), ("c1", inner)] + keys(g, 2)
    q = f"SELECT {select_list(cols)} FROM t"
    if r.random() < 0.4:
        q += f" WHERE {g.pred(1)}"
    return q


def f_aggregate(g: Gen) -> str:
    r = g.rng
    g.scope = [("t", c, ty, n) for c, ty, n in T]
    cols = []
    for j in range(r.randint(1, 3)):
        call, _s = g.aggregate_call(depth=r.choice([0, 0, 1]))
        if r.random() < 0.2:  # a call of an aggregate
            call = r.choice(
                [
                    f"lower(({call})::text)",
                    f"COALESCE(({call})::text, 'z')",
                    f"length(({call})::text)",
                    f"({call}) IS NULL",
                    f"concat({call})",
                ]
            )
        cols.append((f"c{j}", call))
    grouped = r.random() < 0.45
    if grouped:
        cols.insert(0, ("key", "t.g"))
    q = f"SELECT {select_list(cols)} FROM t"
    if r.random() < 0.5:
        q += f" WHERE {g.pred(1)}"
    if grouped:
        q += " GROUP BY t.g"
        if r.random() < 0.2:
            q += f" HAVING {g.aggregate_call(0, False)[0]} IS NOT NULL"
    if r.random() < 0.15:
        q = f"SELECT x.* FROM ({q}) AS x WHERE x.c0 IS NOT NULL"
    return q


FRAMES = [
    "",
    "ORDER BY t.id",
    "PARTITION BY t.g ORDER BY t.id",
    "ORDER BY t.id ROWS BETWEEN 1 FOLLOWING AND 2 FOLLOWING",
    "ORDER BY t.id ROWS BETWEEN 2 PRECEDING AND 1 PRECEDING",
    "ORDER BY t.id ROWS 1 PRECEDING",
    "ORDER BY t.id ROWS BETWEEN CURRENT ROW AND CURRENT ROW EXCLUDE CURRENT ROW",
    "ORDER BY t.i RANGE BETWEEN 1 PRECEDING AND 1 FOLLOWING",
    "ORDER BY t.id GROUPS BETWEEN 1 PRECEDING AND CURRENT ROW",
    "PARTITION BY t.g ORDER BY t.id ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING EXCLUDE GROUP",
    "ORDER BY t.id ROWS BETWEEN 0 PRECEDING AND 0 FOLLOWING",
    "ORDER BY t.id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW EXCLUDE TIES",
    "PARTITION BY t.s ORDER BY t.n NULLS FIRST",
    "ORDER BY t.id RANGE BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING",
]


def f_window(g: Gen) -> str:
    r = g.rng
    g.scope = [("t", c, ty, n) for c, ty, n in T]
    cols = keys(g, 2)
    named = r.random() < 0.2
    for j in range(r.randint(1, 3)):
        over = "w" if named else f"({r.choice(FRAMES)})"
        x = r.random()
        if x < 0.5:
            call, _ = g.aggregate_call(depth=r.choice([0, 1]))
            if "WITHIN GROUP" in call:  # ordered-set aggregates have no window form
                call = "count(*)"
        elif x < 0.85 and g.windows:
            s = r.choice(g.windows)
            built = g.arg_list(s, 0)
            if built is None:
                continue
            call = f"{s.name}({', '.join(built[0])})"
        else:
            call = (
                r.choice(["lag", "lead", "first_value", "last_value"])
                + f"({g.expr(r.choice(['integer', 'text']), 1)})"
            )
        if r.random() < 0.15:
            cols.append((f"w{j}", f"lower(({call} OVER {over})::text)"))
            continue
        cols.append((f"w{j}", f"{call} OVER {over}"))
    q = f"SELECT {select_list(cols)} FROM t"
    if r.random() < 0.4:
        q += f" WHERE {g.pred(1)}"
    if named:
        q += f" WINDOW w AS ({r.choice(FRAMES)})"
    return q


def srf_call(g: Gen, depth: int = 0):
    r = g.rng
    user = [x for x in g.srfs if not x.builtin]
    for _ in range(8):
        s = r.choice(user) if user and r.random() < 0.35 else r.choice(g.srfs)
        if (
            s.builtin and s.name not in COMMON and r.random() < 0.7
        ):  # prefer the set-returning functions in use
            continue
        c = g.call(s, depth)
        if c is not None:
            return c[0], s
    return "generate_series(1, t.i)", None


def f_srf(g: Gen) -> str:
    r = g.rng
    g.scope = [("t", c, ty, n) for c, ty, n in T]
    if r.random() < 0.55:  # in FROM
        call, _ = srf_call(g, depth=r.choice([0, 0, 1]))
        if r.random() < 0.15:  # a scalar function in FROM: one row
            call = g.scalar_call(0)
        alias = "x"
        ordinality = " WITH ORDINALITY" if r.random() < 0.2 else ""
        join = r.choice(
            [
                f"t, {call}{ordinality} AS {alias}",
                f"t CROSS JOIN LATERAL {call}{ordinality} AS {alias}",
                f"t LEFT JOIN LATERAL {call}{ordinality} AS {alias} ON true",
                f"t LEFT JOIN LATERAL {call}{ordinality} AS {alias} ON t.i IS NOT NULL",
            ]
        )
        q = f"SELECT x.*, {select_list(keys(g, 3))} FROM {join}"
        if r.random() < 0.3:
            q += f" WHERE {g.pred(1)}"
        if r.random() < 0.15:
            q = f"SELECT count(*) AS n, max(y.k0) AS m FROM ({q}) AS y"
        return q
    call, _s = srf_call(g, depth=r.choice([0, 1]))
    x = r.random()
    if x < 0.2:
        call = f"lower(({call})::text)"
    elif x < 0.3:
        call = f"({call})::text"
    cols = [("c0", call)] + keys(g, 3)
    if r.random() < 0.3:
        cols.append(("c1", g.scalar_call(0)))
    q = f"SELECT {select_list(cols)} FROM t"
    if r.random() < 0.4:
        q += f" WHERE {g.pred(1)}"
    return q


def f_placement(g: Gen) -> str:
    """Calls in JOIN ON, correlated subqueries, CTEs read twice, UNION branches, outer-level aggregates."""
    r = g.rng
    x = r.random()
    g.scope = [("t", c, ty, n) for c, ty, n in T]
    if x < 0.2:
        g.scope = [("t", c, ty, n) for c, ty, n in T] + [
            ("u", c, ty, n) for c, ty, n in U
        ]
        on = f"t.id = u.id AND {g.scalar_call(0)} IS NOT NULL"
        cols = [("c0", g.scalar_call(1)), ("k0", "u.i"), ("k1", "u.s"), ("k2", "t.i")]
        return f"SELECT {select_list(cols)} FROM t {r.choice(['LEFT', 'RIGHT', 'FULL', 'INNER'])} JOIN u ON {on}"
    if x < 0.4:
        outer = g.scalar_call(0)
        g.scope = [("u", c, ty, n) for c, ty, n in U] + [
            ("t", c, ty, n) for c, ty, n in T
        ]
        inner = g.scalar_call(0)
        return f"SELECT {outer} AS c0, (SELECT {inner} FROM u WHERE u.id = t.id) AS c1, t.i AS k0 FROM t"
    if x < 0.55:
        call = g.scalar_call(1)
        return (
            f"WITH c AS (SELECT {call} AS v, t.i AS i FROM t) "
            f"SELECT c1.v AS c0, c2.v AS c1, c1.i AS k0 FROM c AS c1 JOIN c AS c2 ON c1.i = c2.i"
            + (" WHERE c1.v IS NOT NULL" if r.random() < 0.5 else "")
        )
    if x < 0.7:
        a, b = g.scalar_call(0), g.scalar_call(0)
        return (
            f"SELECT ({a})::text AS c0 FROM t UNION ALL SELECT ({b})::text AS c0 FROM t"
        )
    if (
        x < 0.85
    ):  # an aggregate whose arguments are all outer: it belongs to the outer query
        agg = r.choice(
            ["max", "min", "sum", "count", "bool_and", "array_agg", "string_agg"]
        )
        arg = {"bool_and": "t.i > 0", "string_agg": "t.s, ','"}.get(agg, "t.i")
        sub = r.choice(
            [
                f"(SELECT {agg}({arg}) FROM u LIMIT 1)",
                f"(SELECT {agg}({arg}))",
                f"(SELECT {agg}({arg}) + 0 FROM u WHERE u.i > 0 LIMIT 1)"
                if agg in ("max", "min", "sum", "count")
                else f"(SELECT {agg}({arg}))",
            ]
        )
        return (
            f"SELECT {sub} AS c0, count(*) AS c1 FROM t"
            if r.random() < 0.5
            else f"SELECT {sub} AS c0 FROM t WHERE t.i IS NOT NULL"
        )
    call = g.scalar_call(1)
    return f"SELECT d.v AS c0, d.k AS k0 FROM (SELECT {call} AS v, t.s AS k FROM t WHERE {g.pred(0)}) AS d WHERE d.v IS NOT NULL OR d.k IS NULL"


def f_sharing(g: Gen) -> str:
    """The same call twice on one row: shared unknown part, unless VOLATILE (or a volatile argument)."""
    r = g.rng
    g.scope = [("t", c, ty, n) for c, ty, n in T]
    call = g.scalar_call(depth=r.choice([0, 1]))
    if r.random() < 0.2:  # a volatile argument inside an immutable call
        call = r.choice(
            [
                "array_position(t.ai, (random() * 3)::int)",
                "nullif(t.i, (random() * 2)::int)",
                "split_part(t.s, ',', (random() * 3)::int + 1)",
                "(t.jb -> (random() * 2)::int)",
            ]
        )
    if r.random() < 0.08:  # GUC changed in the middle of the statement
        v = f"fz.v{r.randrange(10**9)}"  # a setting this session never saw: current_setting gives NULL
        return (
            f"SELECT current_setting('{v}', true) AS c0, set_config('{v}', CASE WHEN t.i IS NULL THEN '' ELSE 'v' END, false) AS c1, "
            f"current_setting('{v}', true) AS c2 FROM t"
        )
    shape = r.choice(
        [
            f"SELECT {call} AS c0, t.i AS k0 FROM t WHERE {call} IS NOT NULL",
            f"SELECT {call} AS c0, CASE WHEN {call} IS NULL THEN 1 END AS c1 FROM t",
            f"SELECT {call} AS c0 FROM t WHERE {call} IS NULL",
            f"SELECT t.g AS key, max({call}) AS c0, CASE WHEN max({call}) IS NULL THEN 1 END AS c1 FROM t GROUP BY t.g",
            f"SELECT {call} AS c0, ({call}) IS NULL AS c1, num_nulls({call}) AS c2 FROM t",
            f"SELECT x.c0 FROM (SELECT {call} AS c0 FROM t WHERE {call} IS NOT NULL) AS x",
        ]
    )
    return shape


def f_operators(g: Gen) -> str:
    """Operators and casts: built-in ones, and (shadow database) ones backed by user functions."""
    r = g.rng
    g.scope = [("t", c, ty, n) for c, ty, n in T]
    e = r.choice(
        [
            f"{g.expr('text', 0)} + {g.expr('text', 0)}",
            f"({g.expr('integer', 0)})::ext.pair",
            f"CAST({g.expr('integer', 0)} AS ext.pair)",
            f"{g.expr('integer', 0)} + {g.expr('integer', 0)}",
            f"{g.expr('text', 0)} || {g.expr('text', 0)}",
            f"({g.expr('text', 0)})::int4range",
            f"{g.expr('jsonb', 0)} - {g.expr('text', 0)}",
            f"({g.expr('integer', 0)})::text",
        ]
    )
    cols = [("c0", e)] + keys(g, 2)
    q = f"SELECT {select_list(cols)} FROM t"
    if r.random() < 0.3:
        q += f" WHERE {g.pred(0)}"
    return q


FAMILIES = {
    "scalar": f_scalar,
    "where": f_where,
    "nested": f_nested,
    "aggregate": f_aggregate,
    "window": f_window,
    "set-returning": f_srf,
    "placement": f_placement,
    "sharing": f_sharing,
    "operators": f_operators,
}


def _make(
    seed: int, n: int, db: Db, user: bool, schemas: set[str], tag: str
) -> list[str]:
    sigs = [s for s in load_sigs(db) if s.schema in schemas]
    g = Gen(random.Random(f"{tag}:{seed}"), sigs, user)
    families = list(FAMILIES.values())
    return [families[i % len(families)](g) for i in range(n)]


def generate(seed: int, n: int, db: Db) -> list[str]:
    return _make(seed, n, db, False, {"pg_catalog"}, "calls")


def generate_udf(seed: int, n: int, db: Db) -> list[str]:
    return _make(seed, n, db, True, {"pg_catalog", "ext"}, "calls-udf")


def generate_shadow(seed: int, n: int, db: Db) -> list[str]:
    return _make(seed, n, db, True, {"pg_catalog", "ext", "ext_shadow"}, "calls-shadow")


def generate_shadow_first(seed: int, n: int, db: Db) -> list[str]:
    return _make(
        seed, n, db, True, {"pg_catalog", "ext", "ext_shadow"}, "calls-shadow-first"
    )
