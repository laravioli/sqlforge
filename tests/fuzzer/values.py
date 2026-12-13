"""Typed edge values for function arguments, and polymorphic types instantiated."""

from __future__ import annotations

import random

POOLS = {
    "integer": [
        "0",
        "1",
        "-1",
        "2",
        "3",
        "7",
        "10",
        "100",
        "2147483647",
        "-2147483648",
    ],
    "smallint": ["0", "1", "-1", "2", "32767", "-32768"],
    "bigint": [
        "0",
        "1",
        "-1",
        "2",
        "42",
        "9223372036854775807",
        "-9223372036854775808",
    ],
    "numeric": [
        "0",
        "1",
        "-1",
        "1.5",
        "-2.25",
        "'NaN'",
        "'Infinity'",
        "'-Infinity'",
        "123456789.123456789",
        "0.000001",
        "1e20",
        "2",
    ],
    "double precision": [
        "0",
        "1",
        "-1",
        "0.5",
        "2",
        "'NaN'",
        "'Infinity'",
        "'-Infinity'",
        "1e308",
        "'-0'",
        "1e-300",
    ],
    "real": ["0", "1", "-1.5", "'NaN'", "'Infinity'", "3.4e38"],
    "text": [
        "''",
        "'a'",
        "'abc'",
        "'a,b'",
        "' '",
        "'Hello World'",
        "'é'",
        "'1'",
        "'{1,2}'",
        "'a.b'",
        "'%'",
        "'x'",
        "'ab'",
        "'NULL'",
        "'2024-01-01'",
        "'day'",
        "'month'",
        "'hex'",
        "'base64'",
        "'escape'",
        "'NFC'",
        "'{a}'",
        "'{k}'",
        "'[1,2]'",
        "'{\"a\": 1}'",
        "'%s'",
        "'%s %s'",
        "'%I'",
        "'%L'",
        "','",
        "'a*'",
        "'^a'",
        "'(a)'",
        "'i'",
        "'g'",
        "'\\x'",
        "'U&\"\\0061\"'",
        "'abc\\'",
    ],
    "character": ["'a'", "''", "' '"],
    "name": ["'a'", "''", "'pg_catalog'"],
    "boolean": ["true", "false"],
    "bytea": ["'\\x'", "'\\x00'", "'\\x616263'", "'abc'", "'\\xff00'"],
    "bit": ["B''", "B'1'", "B'1010'", "B'0000'"],
    "interval": [
        "'0'",
        "'1 day'",
        "'-1 mon'",
        "'1 year 2 mons 3 days 04:05:06'",
        "'00:00:00.000001'",
        "'178000000 years'",
        "'-178000000 years'",
    ],
    "timestamp with time zone": [
        "'infinity'",
        "'-infinity'",
        "'2024-02-29 12:34:56+00'",
        "'epoch'",
        "'1999-12-31 23:59:59.999999+00'",
        "'4713-01-01 00:00:00+00 BC'",
        "'294276-12-31 23:59:59+00'",
    ],
    "timestamp without time zone": [
        "'infinity'",
        "'-infinity'",
        "'2024-02-29 12:34:56'",
        "'epoch'",
        "'1999-12-31 23:59:59.999999'",
        "'4713-01-01 00:00:00 BC'",
        "'294276-12-31 23:59:59'",
    ],
    "date": [
        "'infinity'",
        "'-infinity'",
        "'2024-02-29'",
        "'epoch'",
        "'4713-01-01 BC'",
        "'5874897-12-31'",
    ],
    "time without time zone": ["'00:00'", "'24:00'", "'12:34:56.789'"],
    "time with time zone": ["'00:00+00'", "'24:00-15:59'", "'12:00+05:30'"],
    "jsonb": [
        "'null'",
        "'{}'",
        "'[]'",
        "'[null]'",
        "'{\"k\": null}'",
        "'{\"k\": 1}'",
        "'\"s\"'",
        "'1'",
        "'true'",
        "'[1, [2, null]]'",
        '\'{"a": {"b": null}}\'',
        '\'{"k": "v", "n": [1, 2]}\'',
        "'\"\"'",
    ],
    "jsonpath": [
        "'$'",
        "'$.k'",
        "'$[*]'",
        "'strict $.k'",
        "'$.k ? (@ > 1)'",
        "'lax $.a.b'",
        "'$.n[*]'",
        "'$ ? (@ == null)'",
        "'$.**'",
        "'$.k.type()'",
    ],
    "money": ["'0'", "'1.50'", "'-1'"],
    "pg_lsn": ["'0/0'", "'16/B374D848'", "'FFFFFFFF/FFFFFFFF'"],
    "tid": ["'(0,1)'", "'(4294967295,65535)'"],
    "oid": ["'0'", "'1'", "'4294967295'"],
    "tsvector": ["''", "'a b'", "'a:1 b:2A'", "'fat:2,4 cat:3'"],
    "xid8": ["'0'", "'1'", "'18446744073709551615'"],
    "xid": ["'0'", "'1'", "'3'", "'4294967295'"],
    "inet": ["'127.0.0.1'", "'::1'", "'10.0.0.0/8'", "'0.0.0.0/0'"],
    "lseg": ["'[(0,0),(1,1)]'", "'[(0,0),(0,0)]'"],
    "path": ["'[(0,0),(1,1)]'", "'((0,0),(1,1),(1,0))'"],
    "macaddr": ["'08:00:2b:01:02:03'", "'00:00:00:00:00:00'"],
    "macaddr8": ["'08:00:2b:01:02:03:04:05'"],
    "xml": ["'<a/>'", "'text'", "''", "'<a>b</a>'"],
    "record": [
        "ROW(1, 'a')",
        "ROW(NULL, NULL)",
        "ROW(1, NULL)",
        "ROW()",
        "ROW(NULL::int)",
    ],
    "pz.mood": ["'sad'", "'ok'", "'happy'"],
}
POOLS["json"] = POOLS["jsonb"]
RAW = {"bit", "record"}  # emitted without a cast
RANGES = {
    "integer": (
        "int4range",
        ["'empty'", "'[1,2)'", "'(,)'", "'[1,)'", "'(,5]'", "'[3,3]'"],
    ),
    "bigint": ("int8range", ["'empty'", "'[1,2)'", "'(,)'", "'[1,)'"]),
    "numeric": ("numrange", ["'empty'", "'[1.5,2)'", "'(,)'", "'(,0]'"]),
    "date": (
        "daterange",
        ["'empty'", "'[2024-01-01,infinity)'", "'(,)'", "'[2024-01-01,2024-02-01)'"],
    ),
    "timestamp without time zone": (
        "tsrange",
        ["'empty'", "'[2024-01-01,2024-02-01)'", "'(,)'"],
    ),
    "timestamp with time zone": (
        "tstzrange",
        ["'empty'", "'[2024-01-01+00,2024-02-01+00)'", "'(,)'"],
    ),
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
    "timestamp without time zone",
    "interval",
    "bytea",
]
ANY_TYPES = ELEMENTS + [
    "integer[]",
    "text[]",
    "int4range",
    "record",
    "json",
    "time without time zone",
]


def array_of(rng: random.Random, t: str) -> str:
    if t == "integer" and rng.random() < 0.3:
        return rng.choice(
            [
                "'{{1,2},{3,4}}'::integer[]",
                "'[0:1]={5,6}'::integer[]",
                "'{3,1,2,1}'::integer[]",
            ]
        )
    k = rng.choice([0, 1, 2, 3])
    if k == 0:
        return f"'{{}}'::{t}[]"
    items = [("NULL" if rng.random() < 0.25 else value(rng, t)) for _ in range(k)]
    return f"ARRAY[{', '.join(items)}]::{t}[]"


def value(rng: random.Random, t: str) -> str:
    """A non-NULL SQL expression of type t."""
    if t.endswith("[]"):
        return array_of(rng, t[:-2])
    if t in ("int4range", "int8range", "numrange", "daterange", "tsrange", "tstzrange"):
        base = next(b for b, (r, _) in RANGES.items() if r == t)
        return f"{rng.choice(RANGES[base][1])}::{t}"
    if t.endswith("multirange"):
        r = t.replace("multirange", "range")
        return f"{t}({', '.join(value(rng, r) for _ in range(rng.choice([0, 1, 2])))})"
    v = rng.choice(POOLS[t])
    return v if t in RAW else f"({v})::{t}"


def null(t: str) -> str:
    return "NULL" if t in ("record", '"any"') else f"NULL::{t}"


# ------------------------------------------------------------------ overloads
POLY1 = {
    "anyelement",
    "anyarray",
    "anynonarray",
    "anyenum",
    "anyrange",
    "anymultirange",
}
POLY2 = {
    "anycompatible",
    "anycompatiblearray",
    "anycompatiblenonarray",
    "anycompatiblerange",
    "anycompatiblemultirange",
}


def instantiate(rng: random.Random, types: list[str]) -> list[str]:
    """Concrete types for one call of an overload with these declared argument types."""
    used = set(types)
    if used & {"anyenum"}:
        t1 = "pz.mood"
    elif used & {"anyrange", "anymultirange"}:
        t1 = rng.choice(list(RANGES))
    else:
        t1 = rng.choice(ELEMENTS)
    t2 = (
        rng.choice(list(RANGES))
        if used & {"anycompatiblerange", "anycompatiblemultirange"}
        else rng.choice(ELEMENTS)
    )
    out = []
    for t in types:
        out.append(
            {
                "anyelement": t1,
                "anynonarray": t1,
                "anyenum": t1,
                "anyarray": t1 + "[]",
                "anyrange": RANGES.get(t1, ("int4range",))[0],
                "anymultirange": RANGES.get(t1, ("int4range",))[0].replace(
                    "range", "multirange"
                ),
                "anycompatible": t2,
                "anycompatiblenonarray": t2,
                "anycompatiblearray": t2 + "[]",
                "anycompatiblerange": RANGES.get(t2, ("int4range",))[0],
                "anycompatiblemultirange": RANGES.get(t2, ("int4range",))[0].replace(
                    "range", "multirange"
                ),
                '"any"': rng.choice(ANY_TYPES),
            }.get(t, t)
        )
    return out


def supported(t: str) -> bool:
    base = t.removesuffix("[]")
    return (
        base in POOLS
        or base in POLY1 | POLY2 | {'"any"', "pz.mood"}
        or base.endswith("range")
    )
