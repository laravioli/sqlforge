"""Queries returning composite values over fz (whole rows, ROW(...), arrays)."""

from __future__ import annotations

import random

PATH = ()

REL = {
    "acct": [("id", "int"), ("name", "text"), ("email", "text"), ("score", "int")],
    "orders": [("id", "int"), ("acct_id", "int"), ("total", "int"), ("note", "text")],
    "tag": [("id", "int"), ("label", "text")],
    "nv": [("a", "int"), ("b", "text")],
    "par": [("a", "int"), ("b", "text")],
    "chi": [("a", "int"), ("b", "text")],
    "pa": [("id", "int"), ("name", "text"), ("k", "int")],
    "ft": [("id", "int"), ("name", "text")],
    "audit": [("id", "int")],
    "v_acct": [("id", "int"), ("name", "text"), ("email", "text"), ("score", "int")],
    "v_row": [("uid", "int")],
}
ACCT = ["int", "text", "text", "int"]


def col(rng: random.Random, aliases: list[tuple[str, str]], typ: str) -> str | None:
    c = [(a, n) for a, r in aliases for n, t in REL.get(r, []) if t == typ]
    return "{}.{}".format(*rng.choice(c)) if c else None


def elem(rng: random.Random, aliases: list[tuple[str, str]], typ: str) -> str:
    const, c = ("7" if typ == "int" else "'k'"), col(rng, aliases, typ)
    return rng.choice(
        [const, "NULL"] + ([c, c, f"coalesce({c}, {const})"] if c else [])
    )


def pred(rng: random.Random, aliases: list[tuple[str, str]]) -> str:
    a, r = rng.choice([x for x in aliases if x[1] in REL])
    n, t = rng.choice(REL[r])
    z = "0" if t == "int" else "''"
    p = rng.choice(
        [
            f"{a}.{n} IS NOT NULL",
            f"{a}.{n} IS NULL",
            f"{a} IS NOT NULL",
            f"{a} IS NULL",
            f"NOT ({a} IS NULL)",
            f"{a}.{n} = {'1' if t == 'int' else repr('a')}",
            f"{a}.{n} IN ({'1, 2' if t == 'int' else repr('a')})",
            f"coalesce({a}.{n}, {z}) = {z}",
        ]
    )
    return f"NOT ({p})" if rng.random() < 0.1 else p


def where(rng: random.Random, aliases: list[tuple[str, str]]) -> str:
    if rng.random() < 0.4:
        return ""
    ps = [pred(rng, aliases) for _ in range(rng.choice([1, 1, 2]))]
    return " WHERE " + f" {rng.choice(['AND', 'OR'])} ".join(ps)


def composite(
    rng: random.Random, aliases: list[tuple[str, str]]
) -> str:  # an expression whose value is a composite
    a, r = rng.choice(aliases)
    same = [x for x, y in aliases if y == r and x != a]
    k = rng.random()
    if r == "lateral":
        return f"{a}.x"
    if r == "v_row" and k < 0.5:
        return f"{a}.r"
    if k < 0.35:
        return a
    if k < 0.50:
        return f"ROW({', '.join(elem(rng, aliases, t) for t in ACCT)})::fz.acct"
    if k < 0.55:
        return f"jsonb_populate_record(NULL::fz.acct, jsonb_build_object('id', {elem(rng, aliases, 'int')}, 'name', {elem(rng, aliases, 'text')}))"
    if k < 0.63:
        return f"(SELECT x FROM fz.acct x WHERE x.id = {elem(rng, aliases, 'int')} LIMIT 1)"
    if k < 0.69 and same:
        return f"coalesce({same[0]}, {a})"
    if k < 0.74:
        return f"CASE WHEN {pred(rng, aliases)} THEN {a} END"
    if k < 0.77:
        return "fz.mk_acct()"
    if k < 0.85 and r == "audit":
        return rng.choice([f"{a}.r", f"({a}.rs)[1]", f"{a}.rs"])
    if k < 0.93:
        return f"ARRAY(SELECT x FROM fz.orders x WHERE x.acct_id = {elem(rng, aliases, 'int')} ORDER BY x.id)"
    return a


def item(rng: random.Random, aliases: list[tuple[str, str]]) -> str:
    if rng.random() < 0.8:
        return composite(rng, aliases)
    c = col(rng, aliases, rng.choice(["int", "text"]))
    return c or composite(rng, aliases)


def array_agg(rng: random.Random, aliases: list[tuple[str, str]], a: str) -> str:
    order = col(rng, aliases, "int") or "1"
    return rng.choice(
        [
            f"array_agg({a})",
            f"array_agg({a} ORDER BY {order})",
            f"array_agg(DISTINCT {a})",
            f"array_agg({a}) FILTER (WHERE {pred(rng, aliases)})",
            f"coalesce(array_agg({a}) FILTER (WHERE {pred(rng, aliases)}), '{{}}')",
        ]
    )


def query(rng: random.Random) -> str:
    aliases, frm = [], ""
    for i in range(rng.choice([1, 1, 2, 2, 3])):
        r, a = rng.choice(list(REL)), f"t{i}"
        if i == 0:
            frm = f"fz.{r} {a}"
        elif rng.random() < 0.15 and col(
            rng, aliases, "int"
        ):  # LATERAL subquery returning a row
            frm += f" LEFT JOIN LATERAL (SELECT x FROM fz.orders x WHERE x.acct_id = {col(rng, aliases, 'int')} ORDER BY x.id LIMIT 1) {a} ON true"
            r = "lateral"
        else:
            kind = rng.choice(
                [
                    "JOIN",
                    "LEFT JOIN",
                    "LEFT JOIN",
                    "RIGHT JOIN",
                    "FULL JOIN",
                    "CROSS JOIN",
                ]
            )
            if kind == "CROSS JOIN":
                frm += f" CROSS JOIN fz.{r} {a}"
            else:
                left = col(rng, aliases, "int") or "1"
                right = f"{a}.{next(n for n, t in REL[r] if t == 'int')}"
                on = (
                    f"{right} = {left}"
                    if kind == "FULL JOIN" or rng.random() < 0.8
                    else rng.choice(["true", "false"])
                )
                frm += f" {kind} fz.{r} {a} ON {on}"
        aliases.append((a, r))
    w = where(rng, aliases) if any(r in REL for _, r in aliases) else ""
    if rng.random() < 0.2:  # one-to-many: an array of composites
        a = composite(rng, aliases)
        others = [x for x, r in aliases if x != a and r in REL]
        if others and rng.random() < 0.5:
            g = rng.choice(others)
            return f"SELECT {g} AS c0, {array_agg(rng, aliases, a)} AS c1 FROM {frm}{w} GROUP BY {g}"
        return (
            f"SELECT {array_agg(rng, aliases, a)} AS c0, count(*) AS c1 FROM {frm}{w}"
        )
    items = ", ".join(
        f"{item(rng, aliases)} AS c{i}" for i in range(rng.choice([1, 2, 3]))
    )
    q = f"SELECT {items} FROM {frm}{w}"
    k = rng.random()
    if k < 0.12:
        return f"SELECT s.* FROM ({q}) s"
    if k < 0.20:
        return f"WITH q AS ({q}) SELECT * FROM q"
    if k < 0.24:
        return f"SELECT (SELECT s.c0 FROM ({q}) s LIMIT 1) AS c0"
    if k < 0.34:
        return f"{q} UNION ALL SELECT {items} FROM {frm}{where(rng, aliases)}"
    return q


def generate(seed: int, n: int) -> list[str]:
    rng = random.Random("composites:" + str(seed))
    return [q for q in (query(rng) for _ in range(n)) if "--" not in q]
