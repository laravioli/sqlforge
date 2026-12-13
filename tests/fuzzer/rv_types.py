"""Queries on rv where PostgreSQL types NULL and literals from their neighbours."""

from __future__ import annotations

import random

PATH = ()

rng = random.Random(0)
pick = rng.choice

SOURCES = [  # FROM clause and the kind of each alias
    ("rv.acc a", {"a": "acc"}),
    ("rv.opt o", {"o": "opt"}),
    ("rv.t t", {"t": "t"}),
    ("rv.chi h", {"h": "chi"}),
    ("rv.v_acc va", {"va": "v_acc"}),
    ("rv.v_mix vm", {"vm": "v_mix"}),
    ("rv.v_lj vl", {"vl": "v_lj"}),
    ("rv.acc a LEFT JOIN rv.opt o ON o.id = a.id", {"a": "acc", "o": "opt"}),
    ("rv.t t LEFT JOIN rv.acc a ON a.id = t.id", {"t": "t", "a": "acc"}),
    ("rv.opt o FULL JOIN rv.t t ON t.id = o.id", {"o": "opt", "t": "t"}),
]
ROWS = ("pr", "acc", "opt", "par", "nest")
FIELDS = {
    "pr": ["x", "y"],
    "acc": ["id", "name", "note", "n"],
    "opt": ["id", "note"],
    "par": ["a", "b"],
    "nest": ["p", "z"],
}
FIELD_TYPE = {
    ("nest", "p"): "pr",
    ("nest", "z"): "int",
    ("pr", "y"): "text",
    ("acc", "name"): "text",
    ("acc", "note"): "text",
    ("opt", "note"): "text",
    ("par", "b"): "text",
}
UNTYPED = {  # literals PostgreSQL types from the context
    "pr": ["NULL", "'(,)'", "'(1,)'", "'(,a)'", "'(1,a)'"],
    "acc": ["NULL", "'(,,,)'", "'(1,n,,)'", "'(,n,,)'"],
    "opt": ["NULL", "'(,)'", "'(1,)'"],
    "par": ["NULL", "'(,)'", "'(1,b)'"],
    "nest": ["NULL", "'(,)'", "'(\"(,)\",)'", "'(,1)'"],
    "text": ["NULL", "'x'", "'(,)'", "''"],
    "int": ["NULL", "'1'"],
    "pra": ["NULL", "'{}'", "'{\"(,)\"}'", "'{NULL}'"],
    "inta": ["NULL", "'{}'", "'{1,NULL}'"],
}
TYPED = {  # values with a type of their own
    "pr": [
        "NULL::rv.pr",
        "ROW(NULL, NULL)::rv.pr",
        "ROW(1, NULL)::rv.pr",
        "'(,)'::rv.pr",
        "ROW(2, 'b')::rv.dpr",
    ],
    "acc": [
        "NULL::rv.acc",
        "ROW(NULL, NULL, NULL, NULL)::rv.acc",
        "ROW(1, 'n', NULL, NULL)::rv.acc",
        "(SELECT x FROM rv.acc x ORDER BY x.id LIMIT 1)",
    ],
    "opt": ["NULL::rv.opt", "ROW(NULL, NULL)::rv.opt"],
    "par": ["NULL::rv.par", "ROW(NULL, NULL)::rv.par"],
    "nest": [
        "NULL::rv.nest",
        "ROW(ROW(NULL, NULL), NULL)::rv.nest",
        "ROW(NULL, 1)::rv.nest",
    ],
    "text": ["NULL::text", "'y'::text"],
    "int": ["NULL::int", "2"],
    "pra": ["NULL::rv.pr[]", "ARRAY[ROW(NULL, NULL)::rv.pr]", "ARRAY[]::rv.pr[]"],
    "inta": ["NULL::int[]", "ARRAY[1, NULL]", "ARRAY[]::int[]"],
}
TYPES = list(UNTYPED)


def leaves(ty: str, env: dict[str, str]) -> list[str]:
    out = []
    for al, k in env.items():
        out += {
            "acc": {
                "acc": [al, f"{al}::rv.acc", f"{al}.*::rv.acc"],
                "text": [f"{al}.note", f"{al}::text", f"{al}.name"],
                "int": [f"{al}.id", f"{al}.n"],
                "inta": [f"ARRAY[{al}.n]"],
            },
            "opt": {
                "opt": [al, f"{al}::rv.opt"],
                "text": [f"{al}.note"],
                "int": [f"{al}.id"],
            },
            "t": {
                "pr": [f"{al}.r", f"{al}.d", f"({al}.nr).p"],
                "acc": [f"{al}.ar"],
                "nest": [f"{al}.nr"],
                "text": [f"{al}.s", f"{al}.r::text"],
                "int": [f"{al}.id", f"({al}.r).x"],
                "pra": [f"ARRAY[{al}.r]", f"ARRAY[{al}.r, {al}.d]"],
                "inta": [f"ARRAY[({al}.r).x]"],
            },
            "chi": {
                "par": [f"{al}::rv.par", f"({al}.*)::rv.par"],
                "text": [f"{al}.b"],
                "int": [f"{al}.e", f"{al}.a"],
            },
            "v_acc": {"acc": [f"{al}.a"], "int": [f"({al}.a).n"]},
            "v_mix": {
                "pr": [f"{al}.p"],
                "text": [f"{al}.t", f"{al}.note"],
                "int": [f"{al}.id"],
            },
            "v_lj": {"opt": [f"{al}.o"], "int": [f"{al}.id", f"({al}.o).id"]},
        }[k].get(ty, [])
    return out


def leaf(ty: str, env: dict[str, str], untyped: float = 0.3) -> str:
    if rng.random() < untyped:
        return pick(UNTYPED[ty])
    return (
        pick(leaves(ty, env) + TYPED[ty])
        if leaves(ty, env) and rng.random() < 0.7
        else pick(TYPED[ty])
    )


def expr(ty: str, env: dict[str, str], k: int = 2) -> str:
    if k <= 0 or rng.random() < 0.4:
        return leaf(ty, env)
    c = rng.randint(0, 7)
    args = lambda m: ", ".join(expr(ty, env, k - 1) for _ in range(m))
    if c == 0:
        return f"COALESCE({args(rng.randint(2, 3))})"
    if c == 1:
        els = f" ELSE {expr(ty, env, k - 1)}" if rng.random() < 0.6 else ""
        return f"CASE WHEN {pred(env, k - 1)} THEN {expr(ty, env, k - 1)}{els} END"
    if c == 2 and ty not in ("nest",):
        return f"{pick(['GREATEST', 'LEAST'])}({args(2)})"
    if c == 3:
        return f"NULLIF({expr(ty, env, k - 1)}, {expr(ty, env, k - 1)})"
    if c == 4 and ty in ("pra", "inta"):
        el = "pr" if ty == "pra" else "int"
        return f"ARRAY[{expr(el, env, k - 1)}, {expr(el, env, k - 1)}]"
    if c == 5:  # a scalar subquery whose output PostgreSQL resolves (10.6)
        return f"(SELECT {expr(ty, env, k - 1)})"
    if c == 6 and ty == "text":
        return f"{expr(pick(ROWS), env, k - 1)}::text"
    if c == 7:  # a field: the field's own type
        for (row, f), fty in [
            *FIELD_TYPE.items(),
            (("pr", "x"), "int"),
            (("acc", "id"), "int"),
            (("acc", "n"), "int"),
            (("opt", "id"), "int"),
            (("par", "a"), "int"),
        ]:
            if fty == ty and rng.random() < 0.3:
                return f"({expr(row, env, k - 1)}).{f}"
    return leaf(ty, env)


def pred(env: dict[str, str], k: int = 1) -> str:
    ty = pick(TYPES)
    e = expr(ty, env, k)
    p = f"{e} IS {pick(['', 'NOT '])}NULL"
    if ty in ROWS and rng.random() < 0.3:
        p = f"({e}).{pick(FIELDS[ty])} IS {pick(['', 'NOT '])}NULL"
    if k > 0 and rng.random() < 0.25:
        p = f"({p} {pick(['AND', 'OR'])} {pred(env, k - 1)})"
    return f"NOT {p}" if rng.random() < 0.1 else p


def branch(tys: list[str], untyped: float):
    frm, env = pick(SOURCES)
    cols = []
    for i, ty in enumerate(tys):
        e = (
            pick(UNTYPED[ty])
            if rng.random() < untyped
            else expr(ty, env, rng.randint(0, 2))
        )
        cols.append(f"{e} AS k{i}")
    where = f" WHERE {pred(env)}" if rng.random() < 0.4 else ""
    if rng.random() < 0.15:
        return f"SELECT {', '.join(cols)}"  # no FROM: one row
    return f"SELECT {', '.join(cols)} FROM {frm}{where}"


def setop(tys: list[str], depth: int):
    """a set operation tree; PostgreSQL types each node from its two sides (pairwise)"""
    if depth <= 0 or rng.random() < 0.3:
        return branch(tys, pick([0.0, 0.4, 0.8]))
    op = pick(
        [
            "UNION ALL",
            "UNION ALL",
            "UNION",
            "INTERSECT",
            "EXCEPT",
            "INTERSECT ALL",
            "EXCEPT ALL",
        ]
    )
    l, r = setop(tys, depth - 1), setop(tys, depth - 1)
    l = f"({l})" if " UNION" in l or " INTERSECT" in l or " EXCEPT" in l else l
    r = f"({r})" if " UNION" in r or " INTERSECT" in r or " EXCEPT" in r else r
    return f"{l} {op} {r}"


def outer(tys: list[str]):
    i = rng.randrange(len(tys))
    ty = tys[i]
    if ty in ROWS and rng.random() < 0.35:
        f = pick(FIELDS[ty])
        return f"(s.k{i}).{f} IS {pick(['', 'NOT '])}NULL"
    return f"s.k{i} IS {pick(['', 'NOT '])}NULL"


def query():
    tys = rng.choices(TYPES, weights=[4, 3, 2, 2, 2, 2, 1, 2, 1], k=rng.randint(1, 3))
    body = setop(tys, rng.randint(0, 3))
    outs = ", ".join(f"s.k{i}" for i in range(len(tys)))
    form = rng.random()
    where = f" WHERE {outer(tys)}" if rng.random() < 0.8 else ""
    if form < 0.5:
        return f"SELECT {outs} FROM ({body}) s{where}"
    if form < 0.8:
        return f"WITH s AS ({body}) SELECT {outs} FROM s{where}"
    if (
        form < 0.9
    ):  # one level more: the subquery's output is read back and tested again
        aliased = ", ".join(f"s.k{i} AS k{i}" for i in range(len(tys)))
        return f"SELECT {outs} FROM (SELECT {aliased} FROM ({body}) s{where}) s"
    i = rng.randrange(len(tys))  # a scalar subquery over the tree
    return f"SELECT x.k FROM (SELECT (SELECT s.k{i} FROM ({body}) s LIMIT 1) AS k) x WHERE x.k IS {pick(['', 'NOT '])}NULL"


def generate(seed: int, n: int) -> list[str]:
    rng.seed("rv_types:" + str(seed))
    return [q for q in (query() for _ in range(n)) if "--" not in q]
