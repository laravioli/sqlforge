"""DML aimed at scoping: USING and NATURAL joins, LATERAL, stars, views."""

from __future__ import annotations

import random

PATH = ()
DML = True


def generate(seed: int, n: int) -> list[str]:
    rng = random.Random("dml_scopes:" + str(seed))
    return [Gen(rng).statement() for _ in range(n)]


# name -> [(column, category, nullable, writable)]
T = {
    "users": [
        ("id", "int", 0, 0),
        ("name", "text", 0, 1),
        ("email", "email", 1, 1),
        ("bio", "text", 1, 1),
        ("age", "int", 1, 1),
        ("mood", "mood", 1, 1),
        ("addr", "addr", 1, 1),
        ("created_at", "ts", 0, 1),
        ("updated_at", "ts", 1, 1),
        ("deleted_at", "ts", 1, 1),
    ],
    "profiles": [
        ("user_id", "int", 0, 1),
        ("display_name", "text", 1, 1),
        ("avatar_url", "text", 1, 1),
        ("settings", "json", 0, 1),
    ],
    "posts": [
        ("id", "int", 0, 1),
        ("author_id", "int", 0, 1),
        ("title", "text", 0, 1),
        ("body", "text", 1, 1),
        ("published_at", "ts", 1, 1),
        ("views", "int", 0, 1),
        ("tags", "arr", 1, 1),
    ],
    "comments": [
        ("id", "int", 0, 1),
        ("post_id", "int", 0, 1),
        ("author_id", "int", 1, 1),
        ("parent_id", "int", 1, 1),
        ("content", "text", 0, 1),
        ("created_at", "ts", 1, 1),
    ],
    "sessions": [
        ("token", "uuid", 0, 1),
        ("user_id", "int", 0, 1),
        ("expires_at", "ts", 0, 1),
        ("ip", "inet", 1, 1),
    ],
    "products": [
        ("id", "int", 0, 1),
        ("sku", "text", 0, 1),
        ("name", "text", 0, 1),
        ("price", "num", 1, 1),
        ("stock", "int", 1, 1),
    ],
    "orders": [
        ("id", "int", 0, 1),
        ("user_id", "int", 1, 1),
        ("status", "text", 0, 1),
        ("total", "num", 1, 1),
        ("note", "text", 1, 1),
        ("shipped_at", "ts", 1, 1),
    ],
    "order_items": [
        ("order_id", "int", 0, 1),
        ("product_id", "int", 0, 1),
        ("qty", "int", 0, 1),
        ("price", "num", 1, 1),
    ],
    "counters": [("key", "text", 0, 1), ("value", "int", 0, 1), ("note", "text", 1, 1)],
    "audit_log": [
        ("id", "int", 0, 1),
        ("table_name", "text", 0, 1),
        ("row_id", "int", 1, 1),
        ("action", "text", 0, 1),
        ("payload", "json", 1, 1),
        ("at", "ts", 0, 1),
    ],
    "active_users": [
        ("id", "int", 0, 0),
        ("name", "text", 0, 1),
        ("email", "email", 1, 1),
        ("bio", "text", 1, 1),
        ("age", "int", 1, 1),
    ],
    "post_titles": [
        ("id", "int", 0, 0),
        ("title", "text", 0, 1),
        ("body", "text", 1, 0),
        ("author_id", "int", 0, 1),
    ],
}
VIEWS = {"active_users", "post_titles"}
TABLES = [t for t in T if t not in VIEWS]
REQUIRED = {  # NOT NULL columns without default, per table (what an INSERT must give)
    "users": ["name"],
    "profiles": ["user_id"],
    "posts": ["author_id", "title"],
    "comments": ["post_id", "content"],
    "sessions": ["user_id", "expires_at"],
    "products": ["id", "sku", "name"],
    "orders": [],
    "order_items": ["order_id", "product_id", "qty"],
    "counters": ["key"],
    "audit_log": ["table_name", "action"],
    "active_users": ["name"],
    "post_titles": ["title", "author_id"],
}
LINKS = [
    ("users", "id", "posts", "author_id"),
    ("users", "id", "comments", "author_id"),
    ("users", "id", "sessions", "user_id"),
    ("users", "id", "orders", "user_id"),
    ("users", "id", "profiles", "user_id"),
    ("posts", "id", "comments", "post_id"),
    ("orders", "id", "order_items", "order_id"),
    ("products", "id", "order_items", "product_id"),
    ("comments", "id", "comments", "parent_id"),
    ("orders", "status", "counters", "key"),
    ("users", "id", "audit_log", "row_id"),
    ("active_users", "id", "posts", "author_id"),
    ("post_titles", "id", "comments", "post_id"),
    ("users", "id", "active_users", "id"),
]
CONFLICT = {
    "counters": "key",
    "profiles": "user_id",
    "products": "id",
    "sessions": "token",
}
CMP = {"int", "num", "text", "ts", "email"}


class Src:
    """a FROM item: alias, columns [(name, category)], the SQL text, the base table ('' if none)"""

    def __init__(
        self,
        alias: str,
        cols: list[tuple[str, str]],
        sql: str,
        table: str = "",
    ) -> None:
        self.alias, self.cols, self.sql, self.table = alias, cols, sql, table


def qident(r: random.Random, name: str) -> str:
    return f'"{name}"' if r.random() < 0.08 else name


class Gen:
    def __init__(self, r: random.Random) -> None:
        self.r = r
        self.n = 0

    def p(self, cast: str | None = None) -> str:
        self.n += 1
        return f":p{self.n}" + (f"::{cast}" if cast else "")

    def lit(self, k: str | None, null_ok: bool | int = True) -> str:
        r = self.r
        if null_ok and r.random() < 0.2:
            return "NULL"
        return {
            "int": lambda: r.choice(["1", "2", "3", "0", self.p()]),
            "num": lambda: r.choice(["0", "1.5", "2", self.p()]),
            "text": lambda: r.choice(
                ["'a'", "''", "' '", "'erase'", "'pending'", "'n'", self.p()]
            ),
            "email": lambda: r.choice(["'a@b'", "'x@example.com'"]),
            "ts": lambda: r.choice(["now()", "now() - interval '1 day'", self.p()]),
            "json": lambda: r.choice(["'{}'::jsonb", "'{\"a\": 1}'::jsonb"]),
            "uuid": lambda: "gen_random_uuid()",
            "inet": lambda: "'127.0.0.1'::inet",
            "arr": lambda: r.choice(
                ["ARRAY['a']", "ARRAY['pg', NULL]", "'{}'::text[]"]
            ),
            "mood": lambda: "'ok'::mood",
            "addr": lambda: r.choice(
                ["ROW('s', NULL, 'z')::address", "ROW('s', 'c', 'z')::address"]
            ),
        }.get(k or "", lambda: "NULL")()

    # ------------------------------------------------------------------ sources
    def table(
        self, alias: str, t: str | None = None, tables: list[str] | None = None
    ) -> Src:
        t = t or self.r.choice(tables or TABLES)
        return Src(
            alias, [(c, k) for c, k, *_ in T[t]], f"{t} {alias}" if alias != t else t, t
        )

    def derived(self, alias: str) -> Src:
        r = self.r
        t = r.choice(TABLES)
        cols = r.sample(T[t], r.randint(1, min(3, len(T[t]))))
        inner = self.table("z", t)
        where = f" WHERE {self.pred([inner], 0)}" if r.random() < 0.6 else ""
        if r.random() < 0.4:  # column alias list
            names = [f"{alias}c{i}" for i in range(len(cols))]
            sql = f"(SELECT {', '.join('z.' + c for c, *_ in cols)} FROM {t} z{where}) {alias}({', '.join(names)})"
            return Src(alias, [(n, k) for n, (_, k, *__) in zip(names, cols)], sql)
        sql = f"(SELECT {', '.join('z.' + c for c, *_ in cols)} FROM {t} z{where}) {alias}"
        return Src(alias, [(c, k) for c, k, *_ in cols], sql)

    def lateral(self, alias: str, prev: Src) -> Src | None:
        """LATERAL aggregate over a table linked to a previous source (never the DML target)"""
        r = self.r
        for lk in r.sample(LINKS, len(LINKS)):
            for a, ac, b, bc in (
                (lk[0], lk[1], lk[2], lk[3]),
                (lk[2], lk[3], lk[0], lk[1]),
            ):
                if prev.table == a:
                    x = r.choice([c for c, k, *_ in T[b] if k in CMP])
                    sql = (
                        f"LATERAL (SELECT count(*) AS n, max(x.{x}::text) AS m FROM {b} x "
                        f"WHERE x.{bc} = {prev.alias}.{ac}) {alias}"
                    )
                    return Src(alias, [("n", "int"), ("m", "text")], sql)
        return None

    def link_cond(self, s1: Src, s2: Src) -> str:
        r = self.r
        if s1.table and s2.table:
            opts = [lk for lk in LINKS if {lk[0], lk[2]} == {s1.table, s2.table}]
            if opts:
                lk = r.choice(opts)
                if lk[0] == s1.table and (lk[2] != s1.table or r.random() < 0.5):
                    return f"{s1.alias}.{lk[1]} = {s2.alias}.{lk[3]}"
                return f"{s1.alias}.{lk[3]} = {s2.alias}.{lk[1]}"
        same = [
            (a, b) for a, ka in s1.cols for b, kb in s2.cols if ka == kb and ka in CMP
        ]
        if same:
            a, b = r.choice(same)
            return f"{s1.alias}.{a} = {s2.alias}.{b}"
        return "TRUE"

    def from_items(self, target: Src, prefix: str = "f"):
        """FROM/USING list: comma items, JOIN ON / USING / NATURAL, LATERAL; returns (sql, sources, conds)"""
        r = self.r
        items, srcs, conds = [], [], []
        for i in range(r.choice([1, 1, 1, 2])):
            roll = r.random()
            s = (
                self.derived(f"{prefix}{i}")
                if roll < 0.2
                else self.table(f"{prefix}{i}")
            )
            sql = s.sql
            group = [s]
            if r.random() < 0.35:  # a joined second table inside this item
                j = self.table(f"{prefix}{i}j")
                shared = sorted({c for c, _ in s.cols} & {c for c, _ in j.cols})
                kind = r.choice(
                    ["JOIN", "LEFT JOIN", "RIGHT JOIN", "FULL JOIN", "USING", "NATURAL"]
                )
                if kind == "USING" and shared and s.table:
                    sql += f" JOIN {j.sql} USING ({r.choice(shared)})"
                elif kind == "NATURAL" and s.table:
                    sql += f" NATURAL JOIN {j.sql}"
                else:
                    kind = kind if kind not in ("USING", "NATURAL") else "JOIN"
                    sql += f" {kind} {j.sql} ON {self.link_cond(s, j)}"
                group.append(j)
            items.append(sql)
            srcs.extend(group)
            conds.append(self.link_cond(target, s))
        if r.random() < 0.25:
            lat = self.lateral(f"{prefix}l", r.choice(srcs))
            if lat:
                items.append(lat.sql)
                srcs.append(lat)
        return ", ".join(items), srcs, conds

    # ------------------------------------------------------------------ expressions
    def col(
        self, scope: list[Src], cats: set[str] | None = None, qualify: bool = True
    ) -> tuple[str | None, str | None]:
        """a column reference, unqualified when its name is unambiguous in the scope"""
        r = self.r
        cands = [
            (s, c, k) for s in scope for c, k in s.cols if cats is None or k in cats
        ]
        if not cands:
            return None, None
        s, c, k = r.choice(cands)
        unique = sum(1 for s2 in scope for c2, _ in s2.cols if c2 == c) == 1
        if unique and (not qualify or r.random() < 0.3):
            return c, k
        return f"{s.alias}.{c}", k

    def pred(self, scope: list[Src], depth: int = 0) -> str:
        r = self.r
        roll = r.random()
        if depth < 2 and roll < 0.2:
            return f"({self.pred(scope, depth + 1)} {r.choice(['AND', 'OR'])} {self.pred(scope, depth + 1)})"
        if depth < 2 and roll < 0.25:
            return f"NOT ({self.pred(scope, depth + 1)})"
        c, k = self.col(scope)
        roll = r.random()
        if k in CMP and roll < 0.45:
            other, _ = self.col(scope, {k}) if r.random() < 0.3 else (None, None)
            rhs = other or self.lit(k, null_ok=False)
            if k == "email":
                return f"{c} = 'a@b'"
            return r.choice(
                [
                    f"{c} {r.choice(['=', '<>', '<', '>', '<=', '>='])} {rhs}",
                    f"{c} IS DISTINCT FROM {rhs}",
                    f"{c} IN ({self.lit(k, False)}, {self.lit(k)})",
                    f"{c} BETWEEN {self.lit(k, False)} AND {self.lit(k, False)}"
                    if k in ("int", "num", "ts")
                    else f"{c} = {rhs}",
                ]
            )
        if k == "arr" and roll < 0.6:
            return f"'pg' = ANY({c})"
        if k == "addr" and roll < 0.6:
            return f"({c}).city IS {r.choice(['', 'NOT '])}NULL"
        return f"{c} IS {r.choice(['', 'NOT '])}NULL"

    def expr(self, scope: list[Src], merge: bool = False) -> str | None:
        r = self.r
        c, k = self.col(scope)
        roll = r.random()
        if roll < 0.3:
            return c
        if roll < 0.4:
            return f"{c} IS {r.choice(['', 'NOT '])}NULL"
        if roll < 0.5 and k in CMP:
            o, _ = self.col(scope, {k})
            return (
                f"coalesce({c}, {o if o and r.random() < 0.5 else self.lit(k, False)})"
            )
        if roll < 0.58:
            els = f" ELSE {self.lit(k)}" if k in CMP and r.random() < 0.5 else ""
            return f"CASE WHEN {self.pred(scope)} THEN {c}{els} END"
        if roll < 0.64 and k in ("int", "num"):
            return r.choice([f"{c} + 1", f"-{c}", f"greatest({c}, 0)"])
        if roll < 0.7 and k == "text":
            return r.choice([f"nullif({c}, '')", f"{c} || 'x'", f"upper({c})"])
        if roll < 0.74 and k == "addr":
            return f"({c}).{r.choice(['street', 'city', 'zip'])}"
        if roll < 0.77 and k == "arr":
            return f"{c}[1]"
        if roll < 0.8 and k == "json":
            return f"{c} ->> 'a'"
        if roll < 0.86:
            s = r.choice([s for s in scope if s.table] or scope)
            if s.table:
                links = [lk for lk in LINKS if s.table in (lk[0], lk[2])]
                lk = r.choice(links)
                other, oc, mine = (
                    (lk[2], lk[3], lk[1]) if lk[0] == s.table else (lk[0], lk[1], lk[3])
                )
                y = r.choice(T[other])[0]
                agg = r.random() < 0.3
                sel = "count(*)" if agg else f"y.{y}"
                lim = "" if agg else " LIMIT 1"
                return f"(SELECT {sel} FROM {other} y WHERE y.{oc} = {s.alias}.{mine}{lim})"
        if roll < 0.9 and merge:
            return "merge_action()"
        if roll < 0.91:
            return "public.merge_action()"  # a user function, not the MERGE builtin
        if roll < 0.94:
            return r.choice(["NULL::text", "1", "'k'", self.p("text")])
        return c

    def returning(
        self, scope: list[Src], merge: bool = False, star_ok: bool = True
    ) -> str | None:
        r = self.r
        if star_ok and r.random() < 0.15:
            return "*"
        items, names = [], set()
        for i in range(r.randint(1, 4)):
            roll = r.random()
            if star_ok and roll < 0.08:
                items.append(f"{r.choice(scope).alias}.*")
                continue
            e = self.expr(scope, merge)
            if roll < 0.25:  # an alias that collides with a column name of the scope
                alias = r.choice([c for s in scope for c, _ in s.cols])
            else:
                alias = f"r{i}"
            if alias in names:
                alias = f"r{i}"
            names.add(alias)
            items.append(f"{e} AS {alias}")
        return ", ".join(items)

    # ------------------------------------------------------------------ statements
    def target(self, tables: list[str]):
        r = self.r
        t = r.choice(tables)
        alias = r.choice([t, "t", "t", "x"])
        name = r.choice([t, f"public.{t}", qident(r, t)]) if alias != t else t
        return Src(
            alias,
            [(c, k) for c, k, *_ in T[t]],
            f"{name} AS {alias}" if alias != t else name,
            t,
        )

    def insert(self):
        r = self.r
        tgt = self.target(TABLES + ["active_users", "post_titles"])
        t = tgt.table
        writable = [(c, k, n) for c, k, n, w in T[t] if w]
        cols = [x for x in writable if x[0] in REQUIRED[t] or r.random() < 0.4]
        if not cols:
            cols = writable[:1]
        names = ", ".join(c for c, _, _ in cols)
        if r.random() < 0.3:  # INSERT ... SELECT
            src = self.table("s")
            vals = []
            for c, k, n in cols:
                same = [sc for sc, sk in src.cols if sk == k]
                vals.append(
                    f"s.{r.choice(same)}"
                    if same and r.random() < 0.5
                    else self.lit(k, n)
                )
            body = f"SELECT {', '.join(vals)} FROM {src.sql}"
            if r.random() < 0.5:
                body += f" WHERE {self.pred([src])}"
        else:
            body = "VALUES " + ", ".join(
                "(" + ", ".join(self.lit(k, n) for _, k, n in cols) + ")"
                for _ in range(r.choice([1, 1, 2]))
            )
        conflict = ""
        if t in CONFLICT and r.random() < 0.5:
            key = CONFLICT[t]
            upd = [c for c, _, _ in cols if c != key]
            if upd and r.random() < 0.6:
                c = r.choice(upd)
                where = f" WHERE {self.pred([tgt])}" if r.random() < 0.3 else ""
                conflict = (
                    f" ON CONFLICT ({key}) DO UPDATE SET {c} = EXCLUDED.{c}{where}"
                )
            else:
                conflict = " ON CONFLICT DO NOTHING"
        return (
            f"INSERT INTO {tgt.sql} ({names}) {body}{conflict} RETURNING {self.returning([tgt])}",
            [tgt],
        )

    def update(self):
        r = self.r
        tgt = self.target(TABLES + ["active_users", "post_titles"])
        writable = [(c, k, n) for c, k, n, w in T[tgt.table] if w]
        frm, srcs, conds = self.from_items(tgt) if r.random() < 0.7 else ("", [], [])
        scope = [tgt] + srcs
        sets = []
        for c, k, n in r.sample(writable, min(len(writable), r.randint(1, 2))):
            o, _ = self.col(scope, {k})
            v = r.choice(
                [
                    o or "NULL",
                    self.lit(k, n),
                    "DEFAULT" if r.random() < 0.3 else self.lit(k, n),
                ]
            )
            sets.append(f"{c} = {v}")
        preds = list(conds) + ([self.pred(scope)] if r.random() < 0.8 else [])
        where = f" WHERE {' AND '.join(preds)}" if preds else ""
        frm = f" FROM {frm}" if frm else ""
        return (
            f"UPDATE {tgt.sql} SET {', '.join(sets)}{frm}{where} RETURNING {self.returning(scope)}",
            scope,
        )

    def delete(self):
        r = self.r
        tgt = self.target(TABLES + ["active_users"])
        frm, srcs, conds = (
            self.from_items(tgt, "u") if r.random() < 0.6 else ("", [], [])
        )
        scope = [tgt] + srcs
        preds = list(conds) + ([self.pred(scope)] if r.random() < 0.8 else [])
        where = f" WHERE {' AND '.join(preds)}" if preds else ""
        using = f" USING {frm}" if frm else ""
        return (
            f"DELETE FROM {tgt.sql}{using}{where} RETURNING {self.returning(scope)}",
            scope,
        )

    def merge(self, source: Src | None = None):
        r = self.r
        lk = r.choice(LINKS)
        (t, tk, s, sk) = lk if r.random() < 0.5 else (lk[2], lk[3], lk[0], lk[1])
        if t == "post_titles":
            t, tk = "posts", "id"
        tgt = Src("t", [(c, k) for c, k, *_ in T[t]], f"{t} t", t)
        if source is not None:
            src, ssql = source, source.sql
        elif r.random() < 0.3:
            src = self.derived("s")
            ssql = src.sql
            sk = src.cols[0][0]
        else:
            src = Src("s", [(c, k) for c, k, *_ in T[s]], f"{s} s", s)
            ssql = src.sql
        skind = dict(src.cols).get(sk)
        tkind = dict(tgt.cols).get(tk)
        on = f"t.{tk} = s.{sk}" if skind == tkind else "TRUE"
        whens = []
        writable = [(c, k, n) for c, k, n, w in T[t] if w]
        for kind in r.sample(["m", "nm", "bs", "m2"], r.randint(1, 3)):
            cond = (
                f" AND {self.pred([tgt] if kind == 'bs' else [tgt, src])}"
                if r.random() < 0.3
                else ""
            )
            c, k, n = r.choice(writable)
            if kind in ("m", "m2"):
                whens.append(
                    f"WHEN MATCHED{cond} THEN {r.choice([f'UPDATE SET {c} = {self.lit(k, n)}', 'DELETE', 'DO NOTHING'])}"
                )
            elif kind == "bs":
                whens.append(
                    f"WHEN NOT MATCHED BY SOURCE{cond} THEN {r.choice([f'UPDATE SET {c} = {self.lit(k, n)}', 'DELETE'])}"
                )
            else:
                req = [(c, k) for c in REQUIRED[t] for c2, k, *_ in T[t] if c2 == c]
                vals = [
                    f"s.{sk}" if c == tk and skind == k else self.lit(k, False)
                    for c, k in req
                ]
                whens.append(
                    f"WHEN NOT MATCHED{cond} THEN INSERT ({', '.join(c for c, _ in req)}) VALUES ({', '.join(vals)})"
                    if req
                    else f"WHEN NOT MATCHED{cond} THEN DO NOTHING"
                )
        scope = [src, tgt]
        return (
            f"MERGE INTO {tgt.sql} USING {ssql} ON {on} {' '.join(whens)} RETURNING {self.returning(scope, True)}",
            scope,
        )

    def dml(self):
        return self.r.choice(
            [
                self.insert,
                self.update,
                self.update,
                self.delete,
                self.delete,
                self.merge,
            ]
        )()

    def statement(self):
        r = self.r
        roll = r.random()
        if roll < 0.4:
            return self.dml()[0]
        # one or two DML WITH queries, read by a SELECT or by another DML
        ctes, srcs = [], []
        for i in range(r.choice([1, 1, 2])):
            sql, scope = self.dml()
            body, _, ret = sql.partition(" RETURNING ")
            if (
                ret == "*" and i == 0 and r.random() < 0.5
            ):  # star through the WITH query
                return f"WITH w0 AS ({sql}) SELECT * FROM w0"
            n = r.randint(1, 3)
            exprs = [self.expr(scope, sql.startswith("MERGE")) for _ in range(n)]
            name = f"w{i}"
            if r.random() < 0.3:  # column alias list
                cols = [f"{name}c{j}" for j in range(n)]
                ctes.append(
                    f"{name}({', '.join(cols)}) AS ({body} RETURNING {', '.join(map(str, exprs))})"
                )
            else:
                cols = [f"{name}c{j}" for j in range(n)]
                ctes.append(
                    f"{name} AS ({body} RETURNING {', '.join(f'{e} AS {c}' for e, c in zip(exprs, cols))})"
                )
            srcs.append(Src(name, [(c, "text") for c in cols], name))
        w = "WITH " + ", ".join(ctes) + " "
        main = r.random()
        a = srcs[0]
        if main < 0.25:
            return w + f"SELECT * FROM {a.alias}"
        if main < 0.4:
            sel = ", ".join(f"{a.alias}.{c}" for c, _ in a.cols)
            j = ""
            if len(srcs) > 1:
                b = srcs[1]
                j = f" {r.choice(['LEFT JOIN', 'FULL JOIN', 'JOIN'])} {b.alias} ON {b.alias}.{b.cols[0][0]}::text = {a.alias}.{a.cols[0][0]}::text"
                sel += f", {b.alias}.{b.cols[-1][0]}"
            where = (
                f" WHERE {a.alias}.{a.cols[-1][0]} IS {r.choice(['', 'NOT '])}NULL"
                if r.random() < 0.4
                else ""
            )
            return w + f"SELECT {sel} FROM {a.alias}{j}{where}"
        if main < 0.5:
            return (
                w
                + f"SELECT (SELECT {a.cols[0][0]} FROM {a.alias} LIMIT 1) AS v, EXISTS (SELECT 1 FROM {a.alias}) AS e, (SELECT count(*) FROM {a.alias}) AS n"
            )
        if main < 0.6 and len(srcs) > 1:
            b = srcs[1]
            return (
                w
                + f"SELECT {a.cols[0][0]}::text AS v FROM {a.alias} UNION ALL SELECT {b.cols[0][0]}::text FROM {b.alias}"
            )
        if main < 0.7:
            return w + (
                f"SELECT u.id, u.email, x.{a.cols[0][0]} FROM users u "
                f"{r.choice(['LEFT JOIN', 'JOIN'])} {a.alias} x ON x.{a.cols[0][0]}::text = u.id::text"
            )
        if main < 0.8:
            return w + (
                f"SELECT u.id, u.name FROM users u WHERE u.id::text IN (SELECT {a.cols[0][0]}::text FROM {a.alias})"
                if r.random() < 0.5
                else f"SELECT count(*) AS n, max({a.cols[0][0]}::text) AS m, min({a.cols[-1][0]}::text) AS lo FROM {a.alias}"
            )
        if main < 0.9:  # MERGE reading the WITH query as source
            src = Src("s", a.cols, f"{a.alias} s")
            sql, _ = self.merge(source=src)
            return w + sql
        sql, _ = r.choice([self.update, self.delete])()
        return w + sql
