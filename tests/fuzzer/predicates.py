"""Every predicate form over pz, in WHERE, the select list, CASE guards and ON."""

from __future__ import annotations

import random
from typing import TypedDict

PATH = ()

rng = random.Random(0)
pick = rng.choice


class Source(TypedDict):
    """a FROM clause and the columns it offers by kind"""

    frm: str
    ints: list[str]
    texts: list[str]
    bools: list[str]
    arrays: list[str]
    comps: list[str]
    others: list[str]


SOURCES: list[Source] = [  # FROM clause, then typed column lists
    {
        "frm": "pz.t t",
        "ints": ["t.a", "t.b", "t.c", "t.id"],
        "texts": ["t.s", "t.s2"],
        "bools": ["t.f", "t.g"],
        "arrays": ["t.arr"],
        "comps": ["t.r", "t.rn"],
        "others": ["t.m::text", "t.p"],
    },
    {
        "frm": "pz.t t LEFT JOIN pz.u u ON {on}",
        "ints": ["t.a", "t.c", "u.a", "u.id"],
        "texts": ["t.s", "u.s"],
        "bools": ["t.f", "u.f"],
        "arrays": ["t.arr"],
        "comps": ["t.r", "u.r"],
        "others": [],
    },
    {
        "frm": "pz.t t JOIN pz.u u ON {on}",
        "ints": ["t.a", "t.b", "u.a"],
        "texts": ["t.s", "u.s"],
        "bools": ["t.f", "u.f", "t.g"],
        "arrays": ["t.arr"],
        "comps": ["t.r", "u.r"],
        "others": [],
    },
    {
        "frm": "pz.vt v",
        "ints": ["v.id", "v.a1", "v.a0"],
        "texts": ["v.sx"],
        "bools": ["v.gt", "v.f"],
        "arrays": ["v.arr"],
        "comps": ["v.rp", "v.r"],
        "others": [],
    },
    {
        "frm": "(SELECT t.id, t.a + 1 AS k, t.a::text AS ka, t.s || t.s2 AS ss, t.f AND t.g AS fg, ROW(t.a, t.s)::pz.pr AS cr, "
        "t.r, CASE WHEN t.f THEN t.a END AS ca, COALESCE(t.b, 0) AS b0, t.arr FROM pz.t t) x",
        "ints": ["x.id", "x.k", "x.ca", "x.b0"],
        "texts": ["x.ka", "x.ss"],
        "bools": ["x.fg"],
        "arrays": ["x.arr"],
        "comps": ["x.cr", "x.r"],
        "others": [],
    },
    {
        "frm": "pz.t t, LATERAL (SELECT u.a AS la, u.r AS lr FROM pz.u u WHERE u.a = t.a) l",
        "ints": ["t.a", "l.la", "t.c"],
        "texts": ["t.s"],
        "bools": ["t.f"],
        "arrays": ["t.arr"],
        "comps": ["t.r", "l.lr"],
        "others": [],
    },
]


class G:
    def __init__(self, src: Source) -> None:
        self.s = src

    def int_(self, k: int = 2) -> str:
        if k <= 0 or rng.random() < 0.4:
            return pick(self.s["ints"] + [str(rng.randint(-1, 2)), "NULL::int"])
        c = rng.randint(0, 12)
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
        if c == 5:
            return f"CASE WHEN {self.pred(k - 1)} THEN {self.int_(k - 1)} ELSE {self.int_(k - 1)} END"
        if c == 6 and self.s["comps"]:
            return f"({pick(self.s['comps'])}).x"
        if c == 7 and self.s["arrays"]:
            return f"{pick(self.s['arrays'])}[1]"
        if c == 8:
            return f"(SELECT max(u2.a) FROM pz.u u2 WHERE u2.id > {self.int_(0)})"
        if c == 9:
            return f"({self.int_(k - 1)})::bigint"
        if c == 10:
            return f"GREATEST({self.int_(k - 1)}, {self.int_(k - 1)})"
        if c == 11:
            return f"(({self.text(k - 1)}) IS NULL)::int"
        return f"({self.int_(k - 1)} * {self.int_(k - 1)})"

    def text(self, k: int = 2) -> str:
        if k <= 0 or rng.random() < 0.4:
            return pick(self.s["texts"] + ["'a'::text", "''::text", "NULL::text"])
        c = rng.randint(0, 7)
        if c == 0:
            return f"({self.text(k - 1)} || {self.text(k - 1)})"
        if c == 1:
            return f"upper({self.text(k - 1)})"
        if c == 2:
            return f"COALESCE({self.text(k - 1)}, {self.text(k - 1)})"
        if c == 3:
            return f"({self.int_(k - 1)})::text"
        if c == 4 and self.s["comps"]:
            return f"({pick(self.s['comps'])}).y"
        if c == 5:
            return f"CASE WHEN {self.pred(k - 1)} THEN {self.text(k - 1)} END"
        if c == 6 and self.s["comps"]:
            return f"({pick(self.s['comps'])})::text"
        return f"NULLIF({self.text(k - 1)}, {self.text(k - 1)})"

    def bool_(self, k: int = 2) -> str:
        if k <= 0 or rng.random() < 0.3:
            return pick(self.s["bools"] + ["NULL::boolean", "true", "false"])
        return f"({self.pred(k - 1)})"

    def array(self, k: int = 1) -> str:
        return pick(
            self.s["arrays"]
            + [
                f"ARRAY[{self.int_(0)}, {self.int_(0)}]",
                "'{}'::int[]",
                "NULL::int[]",
                "ARRAY[NULL]::int[]",
            ]
        )

    def comp(self, k: int = 1) -> str:
        opts = list(self.s["comps"]) + ["'(,)'::pz.pr", "NULL::pz.pr", "'(1,a)'::pz.pr"]
        if k > 0:
            opts += [f"ROW({self.int_(0)}, {self.text(0)})::pz.pr"]
            if self.s["comps"]:
                opts += [
                    f"CASE WHEN {self.pred(0)} THEN {pick(self.s['comps'])} END",
                    f"COALESCE({pick(self.s['comps'])}, {pick(self.s['comps'])})",
                    f"({pick(self.s['comps'])})::pz.dpr",
                ]
        return pick(opts)

    def row(self, k: int = 1) -> str:
        return pick(
            [
                f"ROW({self.int_(k)}, {self.text(k)})",
                f"({self.int_(k)}, {self.text(k)})",
            ]
        )

    def sub_int(self):
        return pick(
            [
                "SELECT u2.a FROM pz.u u2",
                "SELECT u2.a FROM pz.u u2 WHERE u2.a IS NOT NULL",
                "SELECT u2.id FROM pz.u u2 WHERE u2.id < 0",
                f"SELECT u2.a FROM pz.u u2 WHERE u2.id > {self.int_(0)}",
            ]
        )

    def pred(self, k: int = 2) -> str:
        c = rng.randint(0, 27 if k > 0 else 18)
        NOT = "NOT " if rng.random() < 0.3 else ""
        if c == 0:
            return f"{self.int_(k)} IS {NOT}NULL"
        if c == 1:
            return f"{self.text(k)} IS {NOT}NULL"
        if c == 2:
            return f"{self.comp(k)} IS {NOT}NULL"
        if c == 3:
            return f"{self.row(k)} IS {NOT}NULL"
        if c == 4:
            return f"{self.array(k)} IS {NOT}NULL"
        if c == 5:
            return f"{self.bool_(k)} IS {NOT}{pick(['TRUE', 'FALSE'])}"
        if c == 6:
            return f"{self.int_(k)} {pick(['=', '<>', '<', '<=', '>', '>='])} {self.int_(k)}"
        if c == 7:
            return f"{self.text(k)} {pick(['=', '<>', '<'])} {self.text(k)}"
        if c == 8:
            return f"{self.int_(k)} IS {NOT}DISTINCT FROM {self.int_(k)}"
        if c == 9:
            return f"{self.comp(k)} {pick(['=', '<>', 'IS DISTINCT FROM', 'IS NOT DISTINCT FROM', '<'])} {self.comp(k)}"
        if c == 10:
            return f"{self.row(k)} {pick(['=', '<>', '<', '<=', 'IS DISTINCT FROM', 'IS NOT DISTINCT FROM'])} {self.row(k)}"
        if c == 11:
            return f"{self.int_(k)} {NOT}IN ({', '.join(self.int_(0) for _ in range(rng.randint(1, 3)))})"
        if c == 12:
            return f"{self.int_(k)} {NOT}IN ({self.sub_int()})"
        if c == 13:
            return f"{self.int_(k)} {pick(['=', '<>', '<', '>'])} {pick(['ANY', 'ALL'])} ({self.array(k)})"
        if c == 14:
            return f"{self.int_(k)} {pick(['=', '<>', '<', '>'])} {pick(['ANY', 'ALL'])} ({self.sub_int()})"
        if c == 15:
            return f"{self.int_(k)} {NOT}BETWEEN {pick(['', 'SYMMETRIC '])}{self.int_(k)} AND {self.int_(k)}"
        if c == 16:
            return f"{self.text(k)} {NOT}{pick(['LIKE', 'ILIKE'])} {pick(['a%', '%', '', 'A'])!r}".replace(
                '"', "'"
            )
        if c == 17:
            return f"{self.array(k)} {pick(['@>', '<@', '&&'])} {self.array(k)}"
        if c == 18:
            return f"{self.bool_(k)}"
        if c == 19:
            return f"{NOT}EXISTS (SELECT 1 FROM pz.u u3 WHERE u3.a = {self.int_(0)})"
        if c == 20:
            return f"NOT ({self.pred(k - 1)})"
        if c == 21:
            return f"({self.pred(k - 1)} AND {self.pred(k - 1)})"
        if c == 22:
            return f"({self.pred(k - 1)} OR {self.pred(k - 1)})"
        if c == 23:
            return f"CASE WHEN {self.pred(k - 1)} THEN {self.bool_(k - 1)} ELSE {self.bool_(k - 1)} END"
        if c == 24:
            return f"COALESCE({self.bool_(k - 1)}, {self.bool_(k - 1)})"
        if c == 25:
            return f"{self.row(k)} {NOT}IN ({self.row(0)}, {self.row(0)})"
        if c == 26:
            return f"ROW({self.int_(0)}, {self.text(0)}) {NOT}IN (SELECT u4.a, u4.s FROM pz.u u4)"
        return f"{self.array(k)} {pick(['=', '<>'])} {self.array(k)}"


def query():
    src = pick(SOURCES)
    g = G(src)
    frm = src["frm"].replace("{on}", g.pred(1)) if "{on}" in src["frm"] else src["frm"]
    plain = src["ints"] + src["texts"] + src["bools"] + src["arrays"] + src["comps"]
    cols = []
    place = rng.random()
    p = g.pred()
    if place < 0.45:  # predicate as a filter
        where = f" WHERE {p}"
    elif place < 0.75:  # predicate as a value
        where = ""
        cols.append(f"{p} AS pv")
    else:  # predicate as a CASE guard
        where = f" WHERE {g.pred(1)}" if rng.random() < 0.5 else ""
        cols.append(
            f"CASE WHEN {p} THEN {pick([g.int_(1), g.text(1), pick(plain)])} END AS cg"
        )
    cols += [
        f"{c} AS k{i}"
        for i, c in enumerate(rng.sample(plain, min(len(plain), rng.randint(1, 3))))
    ]
    return f"SELECT {', '.join(cols)} FROM {frm}{where}"


def generate(seed: int, n: int) -> list[str]:
    rng.seed("predicates:" + str(seed))
    return [q for q in (query() for _ in range(n)) if "--" not in q]
