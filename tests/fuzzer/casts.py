"""Predicates over pz, every expression maybe wrapped in a cast."""

from __future__ import annotations

import random
from typing import NotRequired, TypedDict

PATH = ()

rng = random.Random(0)
pick = rng.choice


class Source(TypedDict):
    """a FROM clause, the columns it offers by kind, and a WITH clause before it"""

    frm: str
    ints: list[str]
    texts: list[str]
    bools: list[str]
    arrays: list[str]
    comps: list[str]
    rows: list[str]
    cte: NotRequired[str]


SOURCES: list[Source] = [
    {
        "frm": "pz.t t",
        "ints": ["t.a", "t.b", "t.c", "t.id", "t.p"],
        "texts": ["t.s", "t.s2"],
        "bools": ["t.f", "t.g"],
        "arrays": ["t.arr"],
        "comps": ["t.r", "t.rn"],
        "rows": ["t"],
    },
    {
        "frm": "pz.t t LEFT JOIN pz.u u ON {on}",
        "ints": ["t.a", "t.c", "u.a", "u.id"],
        "texts": ["t.s", "u.s"],
        "bools": ["t.f", "u.f"],
        "arrays": ["t.arr"],
        "comps": ["t.r", "u.r"],
        "rows": ["t", "u"],
    },
    {
        "frm": "pz.vt v",
        "ints": ["v.id", "v.a1", "v.a0"],
        "texts": ["v.sx"],
        "bools": ["v.gt", "v.f"],
        "arrays": ["v.arr"],
        "comps": ["v.rp", "v.r"],
        "rows": ["v"],
    },
    {
        "frm": "(SELECT t.id, t.a::bigint AS ab, t.a::text AS at, t.s::varchar(2) AS sv, t.f::int AS fi, "
        "t.arr::bigint[] AS ba, t.r::pz.dpr AS rd, ROW(t.a, t.s)::pz.pr AS cr, t.r::text AS rt, "
        "(t.a + t.b)::numeric AS nb FROM pz.t t) x",
        "ints": ["x.id", "x.ab", "x.fi", "x.nb"],
        "texts": ["x.at", "x.sv", "x.rt"],
        "bools": [],
        "arrays": ["x.ba"],
        "comps": ["x.rd", "x.cr"],
        "rows": [],
    },
    {
        "frm": "(SELECT t.a::text AS v, t.r AS w, t.a AS k FROM pz.t t UNION ALL "
        "SELECT NULL, '(,)', u.a FROM pz.u u) x",
        "ints": ["x.k"],
        "texts": ["x.v"],
        "bools": [],
        "arrays": [],
        "comps": ["x.w"],
        "rows": [],
    },
    {
        "frm": "(SELECT NULL AS v, NULL AS w, 0 AS k UNION ALL "
        "SELECT t.s::text, ROW(t.a, t.s)::pz.pr, t.a FROM pz.t t) x",
        "ints": ["x.k"],
        "texts": ["x.v"],
        "bools": [],
        "arrays": [],
        "comps": ["x.w"],
        "rows": [],
    },
    {
        "frm": "c",
        "ints": ["c.ab", "c.id"],
        "texts": ["c.sv"],
        "bools": ["c.fb"],
        "arrays": [],
        "comps": ["c.rd", "c.cr"],
        "rows": [],
        "cte": "WITH c AS (SELECT t.id, t.a::bigint AS ab, t.s::varchar AS sv, t.f::text::boolean AS fb, "
        "t.r::pz.dpr AS rd, ROW(t.a, t.s)::pz.pr AS cr FROM pz.t t) ",
    },
    {
        "frm": "pz.t t, LATERAL (SELECT u.a::text AS la, u.r::pz.pr AS lr FROM pz.u u WHERE u.a = t.a) l",
        "ints": ["t.a", "t.c"],
        "texts": ["t.s", "l.la"],
        "bools": ["t.f"],
        "arrays": ["t.arr"],
        "comps": ["t.r", "l.lr"],
        "rows": ["t"],
    },
]

INT_CASTS = [
    "int",
    "bigint",
    "numeric",
    "float8",
    "real",
    "smallint",
    "numeric(6, 1)",
    "text::int",
    "text::bigint",
]
TEXT_CASTS = [
    "text",
    "varchar",
    "varchar(1)",
    "char(2)",
    "bpchar",
    "name",
    '"text"',
    "pg_catalog.text",
]
COMP_CASTS = ["pz.pr", "pz.dpr", "pz.dpr2", '"pz"."pr"', "PZ.PR", "record"]


class G:
    def __init__(self, src: Source) -> None:
        self.s = src

    def cast(self, e: str, to: str) -> str:
        return f"({e})::{to}" if rng.random() < 0.5 else f"CAST({e} AS {to})"

    def int_(self, k: int = 2) -> str:
        if k <= 0 or rng.random() < 0.35:
            base = pick(self.s["ints"] + [str(rng.randint(-1, 2)), "NULL::int"])
            return self.cast(base, pick(INT_CASTS)) if rng.random() < 0.3 else base
        c = rng.randint(0, 13)
        if c == 0:
            return f"({self.int_(k - 1)} + {self.int_(k - 1)})"
        if c == 1:
            return f"-({self.int_(k - 1)})"
        if c == 2:
            return f"COALESCE({self.int_(k - 1)}, {self.int_(k - 1)})"
        if c == 3:
            return f"NULLIF({self.int_(k - 1)}, {self.int_(k - 1)})"
        if c == 4:
            return f"CASE WHEN {self.pred(k - 1)} THEN {self.int_(k - 1)} END"
        if c == 5 and self.s["comps"]:
            return f"({self.comp(0)}).x"
        if c == 6 and self.s["arrays"]:
            return f"{pick(self.s['arrays'])}[1]"
        if c == 7:
            return f"(SELECT max(u2.a) FROM pz.u u2 WHERE u2.id > {self.int_(0)})"
        if c == 8:
            return f"(({self.text(k - 1)}) IS NULL)::int"
        if c == 9:
            return f"({self.bool_(k - 1)})::int"
        if c == 10:
            return f"(SELECT count(*) FROM pz.u u2 WHERE u2.a = {self.int_(0)})::int"
        return self.cast(self.int_(k - 1), pick(INT_CASTS))

    def text(self, k: int = 2) -> str:
        if k <= 0 or rng.random() < 0.35:
            base = pick(
                self.s["texts"] + ["'a'::text", "''::text", "NULL::text", "NULL"]
            )
            return self.cast(base, pick(TEXT_CASTS)) if rng.random() < 0.3 else base
        c = rng.randint(0, 9)
        if c == 0:
            return f"({self.text(k - 1)} || {self.text(k - 1)})"
        if c == 1:
            return f"upper({self.text(k - 1)})"
        if c == 2:
            return f"COALESCE({self.text(k - 1)}, {self.text(k - 1)})"
        if c == 3:
            return self.cast(self.int_(k - 1), pick(TEXT_CASTS))
        if c == 4 and self.s["comps"]:
            return f"({self.comp(0)}).y"
        if c == 5:
            return f"CASE WHEN {self.pred(k - 1)} THEN {self.text(k - 1)} END"
        if c == 6:
            return self.cast(self.comp(k - 1), "text")
        if c == 7 and self.s["rows"]:
            return self.cast(pick(self.s["rows"]), "text")
        if c == 8:
            return self.cast(self.array(0), "text")
        return self.cast(self.text(k - 1), pick(TEXT_CASTS))

    def bool_(self, k: int = 2) -> str:
        if k <= 0 or rng.random() < 0.3:
            base = pick(self.s["bools"] + ["NULL::boolean", "true", "false"])
            return self.cast(base, "boolean") if rng.random() < 0.2 else base
        return f"({self.pred(k - 1)})"

    def array(self, k: int = 1) -> str:
        opts = self.s["arrays"] + [
            f"ARRAY[{self.int_(0)}, {self.int_(0)}]",
            "'{}'::int[]",
            "NULL::int[]",
            "ARRAY[NULL]::int[]",
            f"ARRAY[{self.int_(0)}]::bigint[]",
        ]
        a = pick(opts)
        return (
            self.cast(a, pick(["int[]", "bigint[]", "numeric[]"]))
            if rng.random() < 0.25
            else a
        )

    def comp(self, k: int = 1) -> str:
        opts = list(self.s["comps"]) + [
            "'(,)'::pz.pr",
            "NULL::pz.pr",
            "'(1,a)'::pz.pr",
            "'(,)'::pz.dpr",
        ]
        if k > 0:
            opts += [
                self.cast(f"ROW({self.int_(0)}, {self.text(0)})", pick(COMP_CASTS[:5]))
            ]
            if self.s["comps"]:
                opts += [
                    f"CASE WHEN {self.pred(0)} THEN {pick(self.s['comps'])} END",
                    f"COALESCE({pick(self.s['comps'])}, {pick(self.s['comps'])})",
                    self.cast(pick(self.s["comps"]), pick(COMP_CASTS[:5])),
                ]
        return pick(opts)

    def row(self, k: int = 1) -> str:
        r = pick(
            [
                f"ROW({self.int_(k)}, {self.text(k)})",
                f"({self.int_(k)}, {self.text(k)})",
            ]
        )
        return self.cast(r, pick(COMP_CASTS + ["text"])) if rng.random() < 0.4 else r

    def sub_int(self):
        return pick(
            [
                "SELECT u2.a FROM pz.u u2",
                "SELECT u2.a::int FROM pz.u u2 WHERE u2.a IS NOT NULL",
                "SELECT u2.id FROM pz.u u2 WHERE u2.id < 0",
                f"SELECT u2.a FROM pz.u u2 WHERE u2.id > {self.int_(0)}",
                "SELECT (u2.r).x FROM pz.u u2",
            ]
        )

    def pred(self, k: int = 2) -> str:
        c = rng.randint(0, 29 if k > 0 else 19)
        NOT = "NOT " if rng.random() < 0.3 else ""
        if c in (0, 1):
            return f"{self.int_(k)} IS {NOT}NULL"
        if c in (2, 3):
            return f"{self.text(k)} IS {NOT}NULL"
        if c == 4:
            return f"{self.comp(k)} IS {NOT}NULL"
        if c == 5:
            return f"{self.row(k)} IS {NOT}NULL"
        if c == 6:
            return f"{self.array(k)} IS {NOT}NULL"
        if c == 7:
            return f"{self.bool_(k)} IS {NOT}{pick(['TRUE', 'FALSE', 'UNKNOWN'])}"
        if c == 8:
            return f"{self.int_(k)} {pick(['=', '<>', '<', '<=', '>', '>='])} {self.int_(k)}"
        if c == 9:
            return f"{self.text(k)} {pick(['=', '<>', '<'])} {self.text(k)}"
        if c == 10:
            return (
                f"{self.int_(k)} IS {NOT}DISTINCT FROM {pick([self.int_(k), 'NULL'])}"
            )
        if c == 11:
            return f"{self.comp(k)} {pick(['=', '<>', 'IS DISTINCT FROM', 'IS NOT DISTINCT FROM'])} {self.comp(k)}"
        if c == 12:
            return f"{self.int_(k)} {NOT}IN ({', '.join(self.int_(0) for _ in range(rng.randint(1, 3)))})"
        if c == 13:
            return f"{self.int_(k)} {NOT}IN ({self.sub_int()})"
        if c == 14:
            return f"{self.int_(k)} {pick(['=', '<>', '<'])} {pick(['ANY', 'ALL'])} ({self.array(k)})"
        if c == 15:
            return f"{self.int_(k)} {pick(['=', '<>', '>'])} {pick(['ANY', 'ALL'])} ({self.sub_int()})"
        if c == 16:
            return f"{self.int_(k)} {NOT}BETWEEN {self.int_(k)} AND {self.int_(k)}"
        if c == 17:
            return f"{self.text(k)} {NOT}LIKE {pick(['a%', '%', '', 'A'])!r}".replace(
                '"', "'"
            )
        if c == 18:
            return f"{self.bool_(k)}"
        if c == 19:
            return (
                f"{self.text(k)} IS {NOT}DISTINCT FROM {pick([self.text(k), 'NULL'])}"
            )
        if c == 20:
            return f"{NOT}EXISTS (SELECT 1 FROM pz.u u3 WHERE u3.a::text = ({self.int_(0)})::text)"
        if c == 21:
            return f"NOT ({self.pred(k - 1)})"
        if c == 22:
            return f"({self.pred(k - 1)} AND {self.pred(k - 1)})"
        if c == 23:
            return f"({self.pred(k - 1)} OR {self.pred(k - 1)})"
        if c == 24:
            return f"CASE WHEN {self.pred(k - 1)} THEN {self.bool_(k - 1)} ELSE {self.bool_(k - 1)} END"
        if c == 25:
            return f"COALESCE({self.bool_(k - 1)}, {self.bool_(k - 1)})"
        if c == 26:
            l = self.cast(
                f"ROW({self.int_(0)}, {self.text(0)})",
                pick(["pz.pr", "pz.dpr", "record", "text"]),
            )
            r = (
                pick([f"ROW({self.int_(0)}, {self.text(0)})", l, self.comp(0)])
                if "text" not in l[-6:]
                else self.text(0)
            )
            return f"{l} {NOT}IN ({r})"
        if c == 27:
            to = pick(["pz.pr", "record"])
            return f"{self.cast(f'ROW({self.int_(0)}, {self.text(0)})', to)} {pick(['=', '<>'])} ANY (SELECT u4.a, u4.s FROM pz.u u4)"
        if c == 28:
            return f"{self.comp(k)} {NOT}IN ({self.comp(0)}, {self.comp(0)})"
        return (
            f"{self.text(k)} {pick(['=', '<>'])} ANY (SELECT u5.s::text FROM pz.u u5)"
        )


def query():
    src = pick(SOURCES)
    g = G(src)
    frm = src["frm"].replace("{on}", g.pred(1)) if "{on}" in src["frm"] else src["frm"]
    plain = src["ints"] + src["texts"] + src["bools"] + src["arrays"] + src["comps"]
    cols, place, p = [], rng.random(), g.pred()
    if place < 0.45:
        where = f" WHERE {p}"
    elif place < 0.75:
        where = ""
        cols.append(f"{p} AS pv")
    else:
        where = f" WHERE {g.pred(1)}" if rng.random() < 0.5 else ""
        cols.append(
            f"CASE WHEN {p} THEN {pick([g.int_(1), g.text(1), pick(plain)])} END AS cg"
        )
    cols += [
        f"{c} AS k{i}"
        for i, c in enumerate(rng.sample(plain, min(len(plain), rng.randint(1, 3))))
    ]
    if rng.random() < 0.25:  # a cast column, read back through to_col
        cols.append(f"{g.cast(pick(plain), pick(['text', 'varchar']))} AS kc")
    return f"{src.get('cte', '')}SELECT {', '.join(cols)} FROM {frm}{where}"


def generate(seed: int, n: int) -> list[str]:
    rng.seed("casts:" + str(seed))
    return [q for q in (query() for _ in range(n)) if "--" not in q]
