"""Queries on rv mixing casts, whole rows, composite columns and IS [NOT] NULL."""

from __future__ import annotations

import random

PATH = ()

rng = random.Random(0)
pick = rng.choice
SOURCES = [  # FROM clause, the aliases it brings and their kind
    ("rv.acc a", {"a": "acc"}),
    ("rv.opt o", {"o": "opt"}),
    ("rv.t t", {"t": "t"}),
    ("rv.chi h", {"h": "chi"}),
    ("rv.v_acc va", {"va": "v_acc"}),
    ("rv.v_mix vm", {"vm": "v_mix"}),
    ("rv.v_lj vl", {"vl": "v_lj"}),
    ("rv.acc a LEFT JOIN rv.opt o ON o.id = a.id", {"a": "acc", "o": "opt"}),
    ("rv.t t LEFT JOIN rv.acc a ON a.id = t.id", {"t": "t", "a": "acc"}),
    ("rv.opt o LEFT JOIN rv.chi h ON h.a = o.id", {"o": "opt", "h": "chi"}),
    ("rv.v_mix vm JOIN rv.acc a ON a.id = vm.id", {"vm": "v_mix", "a": "acc"}),
]
LIT = {
    "acc": ["'(,,,)'", "'(1,,,)'"],
    "opt": ["'(,)'", "'(1,)'"],
    "pr": ["'(,)'", "'(1,a)'"],
    "par": ["'(,)'"],
    "text": ["'x'", "'(,)'"],
    "int": ["1"],
}


def base(ty: str, env: dict[str, str]) -> list[str]:
    """leaves of type ty from the aliases in env"""
    out = []
    for al, k in env.items():
        if k == "acc":
            out += {
                "acc": [
                    al,
                    f"{al}::rv.acc",
                    f"{al}.*::rv.acc",
                    f"({al}.*)::rv.acc",
                    f"{al}::text::rv.acc",
                ],
                "text": [
                    f"{al}::text",
                    f"{al}.*::text",
                    f"({al}.*)::text",
                    f"{al}.note",
                ],
                "int": [f"{al}.n", f"{al}.id"],
            }.get(ty, [])
        if k == "opt":
            out += {
                "opt": [al, f"{al}::rv.opt", f"{al}.*::rv.opt"],
                "text": [f"{al}::text", f"{al}.note"],
                "int": [f"{al}.id"],
            }.get(ty, [])
        if k == "t":
            out += {
                "pr": [f"{al}.r", f"{al}.d", f"({al}.nr).p"],
                "acc": [f"{al}.ar"],
                "text": [f"{al}.r::text", f"{al}.ar::text", f"{al}.s", f"{al}.d::text"],
                "int": [f"{al}.id", f"({al}.r).x", f"({al}.ar).id", f"({al}.nr).z"],
            }.get(ty, [])
        if k == "chi":
            out += {
                "par": [f"{al}::rv.par", f"({al}.*)::rv.par"],
                "text": [f"{al}::text", f"{al}::rv.par::text", f"{al}.b"],
                "int": [f"{al}.e", f"{al}.a"],
            }.get(ty, [])
        if k == "v_acc":
            out += {
                "acc": [f"{al}.a"],
                "text": [f"{al}::text", f"{al}.a::text"],
                "int": [f"({al}.a).n"],
            }.get(ty, [])
        if k == "v_mix":
            out += {
                "pr": [f"{al}.p"],
                "text": [f"{al}.t", f"{al}.note", f"{al}::text"],
                "int": [f"{al}.id"],
            }.get(ty, [])
        if k == "v_lj":
            out += {
                "opt": [f"{al}.o"],
                "text": [f"{al}.o::text"],
                "int": [f"{al}.id", f"({al}.o).id"],
            }.get(ty, [])
    out += {
        "acc": [
            "ROW(1, 'n', NULL, NULL)::rv.acc",
            "ROW(NULL, NULL, NULL, NULL)::rv.acc",
            "NULL::rv.acc",
            "(SELECT x FROM rv.acc x ORDER BY x.id LIMIT 1)",
        ],
        "opt": ["ROW(NULL, NULL)::rv.opt", "NULL::rv.opt"],
        "pr": [
            "ROW(NULL, NULL)::rv.pr",
            "ROW(1, NULL)::rv.pr",
            "NULL::rv.pr",
            "ROW(NULL, NULL)::rv.dpr",
        ],
        "par": ["ROW(NULL, NULL)::rv.par", "NULL::rv.par"],
        "text": ["NULL::text", "'x'"],
        "int": ["NULL::int", "2"],
    }[ty]
    return out


def expr(ty: str, env: dict[str, str], k: int = 2) -> str:
    if k <= 0 or rng.random() < 0.45:
        return pick(base(ty, env))
    c = rng.randint(0, 5)
    if c == 0:
        return f"COALESCE({expr(ty, env, k - 1)}, {expr(ty, env, k - 1)})"
    if c == 1:
        return f"CASE WHEN {pred(env, k - 1)} THEN {expr(ty, env, k - 1)} ELSE {expr(ty, env, k - 1)} END"
    if c == 2:
        return f"CASE WHEN {pred(env, k - 1)} THEN {expr(ty, env, k - 1)} END"
    if c == 3 and ty != "text":
        return f"NULLIF({expr(ty, env, k - 1)}, {expr(ty, env, k - 1)})"
    if c == 4 and ty == "text":
        return f"{expr(pick(['acc', 'opt', 'pr', 'par']), env, k - 1)}::text"
    return pick(base(ty, env))


def pred(env: dict[str, str], k: int = 1) -> str:
    ty = pick(["acc", "opt", "pr", "par", "text", "int"])
    p = f"{expr(ty, env, k)} IS {pick(['', 'NOT '])}NULL"
    if k > 0 and rng.random() < 0.25:
        p = f"({p} {pick(['AND', 'OR'])} {pred(env, k - 1)})"
    if rng.random() < 0.1:
        p = f"NOT {p}"
    return p


def select(env: dict[str, str], frm: str, ncols: int):
    cols = [
        (ty, expr(ty, env))
        for ty in rng.choices(["acc", "opt", "pr", "par", "text", "int"], k=ncols)
    ]
    where = f" WHERE {pred(env)}" if rng.random() < 0.5 else ""
    return (
        cols,
        f"SELECT {', '.join(f'{e} AS k{i}' for i, (_, e) in enumerate(cols))} FROM {frm}{where}",
    )


def outer_pred(cols: list[tuple[str, str]]) -> str:
    i = rng.randrange(len(cols))
    p = f"s.k{i} IS {pick(['', 'NOT '])}NULL"
    if cols[i][0] in ("acc", "opt", "pr", "par") and rng.random() < 0.3:
        p = f"(s.k{i}).{pick({'acc': ['id', 'note'], 'opt': ['id', 'note'], 'pr': ['x', 'y'], 'par': ['a', 'b']}[cols[i][0]])} IS {pick(['', 'NOT '])}NULL"
    return p


def query():
    frm, env = pick(SOURCES)
    form = rng.random()
    if form < 0.35:  # a value's shape read through a subquery or a CTE
        cols, inner = select(env, frm, rng.randint(1, 3))
        outs = ", ".join(f"s.k{i}" for i in range(len(cols)))
        if rng.random() < 0.5:
            return f"SELECT {outs} FROM ({inner}) s WHERE {outer_pred(cols)}"
        return f"WITH s AS ({inner}) SELECT {outs} FROM s WHERE {outer_pred(cols)}"
    if form < 0.65:  # UNION ALL, NULL or a literal on either side
        ty = pick(["acc", "opt", "pr", "par", "text"])
        frm2, env2 = pick(SOURCES)
        side = lambda e, x: (
            pick(["NULL", pick(LIT[ty]), expr(ty, e)])
            if rng.random() < 0.5
            else expr(ty, e)
        )
        l, r = side(env, ty), side(env2, ty)
        u = f"SELECT {l} AS k0, {expr('int', env)} AS k1 FROM {frm} UNION ALL SELECT {r}, {expr('int', env2)} FROM {frm2}"
        return f"SELECT s.k0, s.k1 FROM ({u}) s WHERE {outer_pred([(ty, ''), ('int', '')])}"
    cols, q = select(env, frm, rng.randint(1, 3))
    return q


def generate(seed: int, n: int) -> list[str]:
    rng.seed("rv_rows:" + str(seed))
    return [q for q in (query() for _ in range(n)) if "--" not in q]
