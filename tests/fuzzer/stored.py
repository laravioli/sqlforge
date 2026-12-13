"""Stored rows of fz.acct mixed with rows built by hand."""

from __future__ import annotations

import random

PATH = ()

rng = random.Random(0)
pick = rng.choice

SOURCES = [
    ("fz.acct u", ["u"]),
    ("fz.acct u LEFT JOIN fz.acct w ON w.id = u.id + {k}", ["u", "w"]),
    (
        "fz.acct u, LATERAL (SELECT v FROM fz.acct v WHERE v.id {op} u.id) l",
        ["u", "l.v"],
    ),
    ("(SELECT a AS r, a.id AS k FROM fz.acct a) x", ["x.r"]),
    ("fz.v_wr vw", ["vw.u"]),
    ("c", ["c.r"]),
    ("(SELECT s FROM (SELECT a AS r FROM fz.acct a) s) y", ["(y.s).r"]),
    (
        "(SELECT s FROM (SELECT a AS r FROM fz.acct a) s UNION ALL SELECT s FROM (SELECT ROW(NULL, NULL, NULL, NULL)::fz.acct AS r) s) z",
        ["(z.s).r"],
    ),
]
BAD = [
    "ROW(NULL, NULL, NULL, NULL)::fz.acct",
    "'(,,,)'::fz.acct",
    "NULL::fz.acct",
    "ROW(1, NULL, NULL, NULL)::fz.acct",
    "ROW(NULL, 'a', NULL, NULL)::fz.acct",
]


def pred(rows: list[str]) -> str:
    r = pick(rows)
    return pick(
        [
            f"({r}).id > {rng.randint(0, 3)}",
            f"({r}).email IS NULL",
            "true",
            f"{r} IS NOT NULL",
            f"({r}).score IS NOT NULL",
        ]
    )


def row(rows: list[str], k: int = 2) -> str:
    if k <= 0 or rng.random() < 0.35:
        return pick(
            rows
            + rows
            + BAD
            + [
                f"{pick(rows)}::fz.acct",
                f"{pick(rows)}::text::fz.acct",
                "(SELECT a FROM fz.acct a ORDER BY a.id LIMIT 1)",
            ]
        )
    c = rng.randint(0, 6)
    if c == 0:
        return f"COALESCE({row(rows, k - 1)}, {row(rows, k - 1)})"
    if c == 1:
        return f"CASE WHEN {pred(rows)} THEN {row(rows, k - 1)} ELSE {row(rows, k - 1)} END"
    if c == 2:
        return f"CASE WHEN {pred(rows)} THEN {row(rows, k - 1)} END"
    if c == 3:
        return f"NULLIF({row(rows, k - 1)}, {row(rows, k - 1)})"
    if c == 4:
        return f"GREATEST({row(rows, k - 1)}, {row(rows, k - 1)})"
    if c == 5:
        return f"({array(rows, k - 1)})[1]"
    return f"(SELECT {pick(['a', pick(BAD)])} FROM fz.acct a WHERE a.id > {rng.randint(0, 5)} ORDER BY a.id LIMIT 1)"


def array(rows: list[str], k: int = 1) -> str:
    c = rng.randint(0, 3)
    if c == 0:
        return f"ARRAY[{row(rows, k)}, {row(rows, k)}]"
    if c == 1:
        return f"ARRAY(SELECT {pick(['a', pick(BAD)])} FROM fz.acct a WHERE a.id > {rng.randint(0, 5)})"
    if c == 2:
        return f"(ARRAY[{row(rows, k)}, {row(rows, k)}])[1:2]"
    return f"COALESCE(ARRAY[{row(rows, k)}], ARRAY[{row(rows, k)}])"


def query():
    frm, rows = pick(SOURCES)
    frm = frm.format(k=rng.randint(0, 9), op=pick(["=", "<>", "<"]))
    cte = "WITH c AS (SELECT a AS r FROM fz.acct a) " if frm == "c" else ""
    form = rng.random()
    if form < 0.15:
        agg = f"array_agg({row(rows, 1)})" + (
            f" FILTER (WHERE {pred(rows)})" if rng.random() < 0.4 else ""
        )
        return f"{cte}SELECT {agg} AS k0 FROM {frm}"
    if form < 0.3:
        frm2, rows2 = pick(SOURCES[:5])
        frm2 = frm2.format(k=rng.randint(0, 9), op="=")
        if rng.random() < 0.5:
            return f"{cte}SELECT {row(rows, 1)} AS k0 FROM {frm} UNION ALL SELECT {row(rows2, 1)} FROM {frm2}"
        return f"{cte}SELECT {array(rows, 1)} AS k0 FROM {frm} UNION ALL SELECT {array(rows2, 1)} FROM {frm2}"
    cols = [
        row(rows) if rng.random() < 0.7 else array(rows)
        for _ in range(rng.randint(1, 3))
    ]
    return f"{cte}SELECT {', '.join(f'{c} AS k{i}' for i, c in enumerate(cols))} FROM {frm}"


def generate(seed: int, n: int) -> list[str]:
    rng.seed("stored:" + str(seed))
    return [q for q in (query() for _ in range(n)) if "--" not in q]
