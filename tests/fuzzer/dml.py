"""DML ... RETURNING over public's DML tables; generate_select: queries on them."""

from __future__ import annotations

import random

PATH = ()
DML = True


def generate(seed: int, n: int) -> list[str]:
    rng = random.Random("dml:" + str(seed))
    return [Gen(rng).statement() for _ in range(n)]


def generate_select(seed: int, n: int) -> list[str]:
    """the generator's select mode: SELECT queries over the same tables, checked like any query"""
    rng = random.Random("dml-select:" + str(seed))
    return [Gen(rng).select() for _ in range(n)]


# table -> [(column, category, nullable, writable)]
T = {
    "users": [
        ("id", "int", 0, 0),
        ("name", "text", 0, 1),
        ("email", "email", 1, 1),
        ("bio", "text", 1, 1),
        ("age", "int", 1, 1),
        ("mood", "mood", 1, 1),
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
}
VIEWS = {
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
T.update(VIEWS)
DEFAULTED = {
    ("post_titles", "id"),
    ("users", "created_at"),
    ("profiles", "settings"),
    ("posts", "id"),
    ("posts", "views"),
    ("comments", "id"),
    ("sessions", "token"),
    ("orders", "id"),
    ("orders", "status"),
    ("counters", "value"),
    ("audit_log", "id"),
    ("audit_log", "at"),
}
LINKS = [
    ("users", "id", "posts", "author_id"),
    ("active_users", "id", "posts", "author_id"),
    ("post_titles", "id", "comments", "post_id"),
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
]
CONFLICT = {
    "counters": "key",
    "profiles": "user_id",
    "products": "id",
    "sessions": "token",
}
COMPARABLE = {"int", "num", "text", "ts", "email"}


class Gen:
    def __init__(self, r: random.Random):
        self.r = r
        self.params = 0

    def param(self, cast: str | None = None):
        self.params += 1
        return f":p{self.params}" + (f"::{cast}" if cast else "")

    def lit(self, cat: str | None, null_ok: bool | int = True) -> str:
        r = self.r
        if null_ok and r.random() < 0.25:
            return "NULL"
        match cat:
            case "int":
                return r.choice(["1", "1", "2", "3", "0", self.param()])
            case "num":
                return r.choice(["0", "1.5", "2", self.param()])
            case "text":
                return r.choice(
                    ["'a'", "''", "' '", "'erase'", "'pending'", self.param()]
                )
            case "email":
                return r.choice(["'a@b'", "'x@example.com'"])
            case "ts":
                return r.choice(["now()", "now() - interval '1 day'", self.param()])
            case "json":
                return r.choice(["'{}'::jsonb", "'{\"a\": 1}'::jsonb"])
            case "uuid":
                return "gen_random_uuid()"
            case "inet":
                return "'127.0.0.1'::inet"
            case "arr":
                return r.choice(["ARRAY['a']", "ARRAY['pg', NULL]", "'{}'::text[]"])
            case "mood":
                return "'ok'::mood"
        return "NULL"

    # ------------------------------------------------------------ expressions
    def cols(self, scope: list[tuple[str, str]], cats: set[str] | None = None):
        return [
            (a, c, k, n)
            for a, t in scope
            for c, k, n, _ in T[t]
            if cats is None or k in cats
        ]

    def pred(self, scope: list[tuple[str, str]], depth: int = 0) -> str:
        r = self.r
        roll = r.random()
        if depth < 2 and roll < 0.2:
            op = r.choice(["AND", "OR"])
            return f"({self.pred(scope, depth + 1)} {op} {self.pred(scope, depth + 1)})"
        if depth < 2 and roll < 0.27:
            return f"NOT ({self.pred(scope, depth + 1)})"
        if roll < 0.33:
            a, t = r.choice(scope)
            link = [lk for lk in LINKS if t in (lk[0], lk[2])]
            if link:
                lk = r.choice(link)
                other, ocol, mine = (
                    (lk[2], lk[3], lk[1]) if lk[0] == t else (lk[0], lk[1], lk[3])
                )
                inner = f"SELECT 1 FROM {other} x WHERE x.{ocol} = {a}.{mine}"
                if r.random() < 0.5:
                    x = self.cols([("x", other)])
                    _xa, xc, _xk, _ = r.choice(x)
                    inner += f" AND x.{xc} IS {r.choice(['', 'NOT '])}NULL"
                return f"{r.choice(['', 'NOT '])}EXISTS ({inner})"
        a, c, k, _n = r.choice(self.cols(scope))
        if k in COMPARABLE and r.random() < 0.5:
            same = [x for x in self.cols(scope, {k}) if (x[0], x[1]) != (a, c)]
            rhs = (
                f"{same[0][0]}.{same[0][1]}"
                if same and r.random() < 0.4
                else self.lit(k, null_ok=False)
            )
            if k == "email":
                rhs = r.choice(["'a@b'", "'x@example.com'"])
            op = r.choice(["=", "<>", ">", "<"]) if k != "email" else "="
            return f"{a}.{c} {op} {rhs}"
        return f"{a}.{c} IS {r.choice(['', 'NOT '])}NULL"

    def expr(self, scope: list[tuple[str, str]], merge: bool = False) -> str:
        r = self.r
        a, c, k, _n = r.choice(self.cols(scope))
        roll = r.random()
        col = f"{a}.{c}"
        if roll < 0.35:
            return col
        if roll < 0.45:
            return f"{col} IS {r.choice(['', 'NOT '])}NULL"
        if roll < 0.55 and k in COMPARABLE:
            same = [x for x in self.cols(scope, {k}) if x[:2] != (a, c)]
            other = (
                f"{same[0][0]}.{same[0][1]}"
                if same and r.random() < 0.5
                else self.lit(k, null_ok=False)
            )
            return f"coalesce({col}, {other})"
        if roll < 0.65:
            els = f" ELSE {self.lit(k)}" if r.random() < 0.5 and k in COMPARABLE else ""
            return f"CASE WHEN {self.pred(scope)} THEN {col}{els} END"
        if roll < 0.72 and k in ("int", "num"):
            return f"{col} + 1"
        if roll < 0.77 and k == "text":
            return r.choice([f"nullif({col}, '')", f"{col} || 'x'"])
        if roll < 0.82:
            link = [lk for lk in LINKS if lk[0] == scope[0][1] or lk[2] == scope[0][1]]
            if link:
                lk = r.choice(link)
                sa, st = scope[0]
                other, ocol, mine = (
                    (lk[2], lk[3], lk[1]) if lk[0] == st else (lk[0], lk[1], lk[3])
                )
                oc = r.choice(T[other])[0]
                return f"(SELECT y.{oc} FROM {other} y WHERE y.{ocol} = {sa}.{mine} LIMIT 1)"
        if roll < 0.86 and merge:
            return "merge_action()"
        if roll < 0.9:
            return r.choice(["NULL::text", "1", "'k'"])
        return col

    def returning(self, scope: list[tuple[str, str]], merge: bool = False) -> str:
        r = self.r
        if r.random() < 0.12:
            return "*"
        items = []
        for i in range(r.randint(1, 4)):
            if r.random() < 0.08:
                items.append(f"{r.choice(scope)[0]}.*")
            else:
                items.append(f"{self.expr(scope, merge)} AS r{i}")
        return ", ".join(items)

    # ------------------------------------------------------------ statements
    def from_items(self, target_alias: str, target: str):
        """0-2 FROM/USING items with conditions linking them to the target"""
        r = self.r
        items, conds, scope = [], [], []
        for i in range(r.choice([0, 1, 1, 2])):
            links = [lk for lk in LINKS if target in (lk[0], lk[2])]
            lk = r.choice(links)
            other, ocol, mine = (
                (lk[2], lk[3], lk[1]) if lk[0] == target else (lk[0], lk[1], lk[3])
            )
            al = f"f{i}"
            if r.random() < 0.2:  # a derived table
                items.append(
                    f"(SELECT * FROM {other} WHERE {self.pred([('z', other)]).replace('z.', '')}) {al}"
                )
            else:
                items.append(f"{other} {al}")
            conds.append(f"{al}.{ocol} = {target_alias}.{mine}")
            scope.append((al, other))
        if items and r.random() < 0.3:  # LEFT JOIN a third table to the first item
            al, t = scope[0]
            links = [lk for lk in LINKS if t in (lk[0], lk[2])]
            lk = r.choice(links)
            other, ocol, mine = (
                (lk[2], lk[3], lk[1]) if lk[0] == t else (lk[0], lk[1], lk[3])
            )
            items[0] += f" LEFT JOIN {other} lj ON lj.{ocol} = {al}.{mine}"
            scope.append(("lj", other))
        return items, conds, scope

    def where(self, scope: list[tuple[str, str]], conds: list[str]) -> str:
        r = self.r
        preds = list(conds)
        if r.random() < 0.7:
            preds.append(self.pred(scope))
        return f" WHERE {' AND '.join(preds)}" if preds else ""

    def insert(self, cte: bool = False):
        r = self.r
        t = r.choice(list(T))
        al = "t"
        cols = [
            (c, k, n)
            for c, k, n, w in T[t]
            if w and (not n and (t, c) not in DEFAULTED or r.random() < 0.5)
        ]
        cols = [x for x in cols if not (t in ("users",) and x[0] == "id")]
        if not cols:
            cols = [(c, k, n) for c, k, n, w in T[t] if w][:1]
        names = ", ".join(c for c, _, _ in cols)
        rows = ", ".join(
            "("
            + ", ".join(self.lit(k, null_ok=n or r.random() < 0.03) for _, k, n in cols)
            + ")"
            for _ in range(r.choice([1, 1, 2]))
        )
        conflict = ""
        if t in CONFLICT and r.random() < 0.5:
            key = CONFLICT[t]
            upd = [c for c, _, _ in cols if c != key]
            if upd and r.random() < 0.5:
                c = r.choice(upd)
                conflict = f" ON CONFLICT ({key}) DO UPDATE SET {c} = EXCLUDED.{c}"
            else:
                conflict = f" ON CONFLICT ({key}) DO NOTHING"
        return f"INSERT INTO {t} AS {al} ({names}) VALUES {rows}{conflict} RETURNING {self.returning([(al, t)])}"

    def update(self):
        r = self.r
        t = r.choice(list(T))
        al = "t"
        items, conds, scope = self.from_items(al, t)
        full = [(al, t)] + scope
        writable = [
            (c, k, n) for c, k, n, w in T[t] if w and not (t == "users" and c == "id")
        ]
        sets = []
        for c, k, n in r.sample(writable, min(len(writable), r.randint(1, 2))):
            same = [x for x in self.cols(full, {k}) if x[1] != c or x[0] != al]
            if same and r.random() < 0.3:
                v = f"{same[0][0]}.{same[0][1]}"
            elif r.random() < 0.2 and k in COMPARABLE:
                v = f"coalesce({al}.{c}, {self.lit(k, null_ok=False)})"
            else:
                v = self.lit(k, null_ok=n or r.random() < 0.1)
            sets.append(f"{c} = {v}")
        frm = f" FROM {', '.join(items)}" if items else ""
        return (
            f"UPDATE {t} {al} SET {', '.join(sets)}{frm}{self.where(full, conds)}"
            f" RETURNING {self.returning(full)}"
        )

    def delete(self):
        r = self.r
        t = r.choice(list(T))
        al = "t"
        items, conds, scope = self.from_items(al, t)
        full = [(al, t)] + scope
        using = f" USING {', '.join(items)}" if items else ""
        return f"DELETE FROM {t} {al}{using}{self.where(full, conds)} RETURNING {self.returning(full)}"

    def merge(self):
        r = self.r
        links = r.choice(LINKS)
        if r.random() < 0.5:
            t, tk, s, sk = links
        else:
            s, sk, t, tk = links
        src = (
            f"(SELECT * FROM {s} WHERE {self.pred([('z', s)]).replace('z.', '')})"
            if r.random() < 0.3
            else s
        )
        scope = [("t", t), ("s", s)]
        whens = []
        writable = [
            (c, k, n) for c, k, n, w in T[t] if w and not (t == "users" and c == "id")
        ]
        for kind in r.sample(
            ["matched", "not_matched", "by_source", "matched2"], r.randint(1, 3)
        ):
            cond = (
                f" AND {self.pred(scope if kind != 'by_source' else [('t', t)])}"
                if r.random() < 0.3
                else ""
            )
            c, k, n = r.choice(writable)
            if kind in ("matched", "matched2"):
                act = r.choice(
                    [f"UPDATE SET {c} = {self.lit(k, n)}", "DELETE", "DO NOTHING"]
                )
                whens.append(f"WHEN MATCHED{cond} THEN {act}")
            elif kind == "by_source":
                act = r.choice([f"UPDATE SET {c} = {self.lit(k, n)}", "DELETE"])
                whens.append(f"WHEN NOT MATCHED BY SOURCE{cond} THEN {act}")
            else:
                req: list[tuple[str, str | None, int | None]] = [
                    (c, k, n)
                    for c, k, n, w in T[t]
                    if w
                    and not n
                    and (t, c) not in DEFAULTED
                    and not (t == "users" and c == "id")
                ]
                vals = [
                    f"s.{sk}" if c == tk else self.lit(k, null_ok=False)
                    for c, k, n in req
                ]
                if tk not in [c for c, _, _ in req]:
                    req.append((tk, None, None))
                    vals.append(f"s.{sk}")
                whens.append(
                    f"WHEN NOT MATCHED{cond} THEN INSERT ({', '.join(c for c, _, _ in req)}) VALUES ({', '.join(vals)})"
                )
        return (
            f"MERGE INTO {t} t USING {src} s ON t.{tk} = s.{sk} {' '.join(whens)}"
            f" RETURNING {self.returning(scope, merge=True)}"
        )

    def select(self):
        """a random SELECT over the same tables (existing engine, regression only)"""
        r = self.r
        t = r.choice([x for x in T if x not in VIEWS])
        items, conds, scope = self.from_items("t", t)
        full = [("t", t)] + scope
        joins = "".join(
            f" {r.choice(['JOIN', 'LEFT JOIN', 'RIGHT JOIN', 'FULL JOIN'])} {it} ON {c}"
            for it, c in zip(items, conds)
        )
        where = f" WHERE {self.pred(full)}" if r.random() < 0.7 else ""
        return f"SELECT {self.returning(full)} FROM {t} t{joins}{where}"

    def statement(self):
        r = self.r
        dml = r.choice(
            [
                self.insert,
                self.update,
                self.delete,
                self.merge,
                self.update,
                self.delete,
            ]
        )()
        if r.random() < 0.55:
            return dml
        # wrap it in a WITH query, read by a SELECT or by another DML
        inner = dml.split(" RETURNING ")
        n = r.randint(1, 3)
        body = (
            inner[0]
            + " RETURNING "
            + ", ".join(
                f"{self.expr(self._dml_scope(dml), merge=dml.startswith('MERGE'))} AS c{i}"
                for i in range(n)
            )
        )
        main = r.random()
        cs = [f"c{i}" for i in range(n)]
        if main < 0.35:
            sel = ", ".join(r.sample([f"x.{c}" for c in cs], r.randint(1, n)))
            where = (
                f" WHERE x.{r.choice(cs)} IS {r.choice(['', 'NOT '])}NULL"
                if r.random() < 0.4
                else ""
            )
            return f"WITH x AS ({body}) SELECT {sel} FROM x{where}"
        if main < 0.5:
            return f"WITH x AS ({body}) SELECT (SELECT x.c0 FROM x LIMIT 1) AS v, EXISTS (SELECT 1 FROM x) AS e"
        if main < 0.62:
            return (
                f"WITH x AS ({body}) SELECT count(*) AS n, max(x.c0::text) AS m FROM x"
            )
        if main < 0.8:
            return (
                f"WITH x AS ({body}) SELECT u.id, u.email, x.c0 FROM users u "
                f"{r.choice(['LEFT JOIN', 'JOIN'])} x ON x.c0::text = u.id::text"
            )
        second = r.choice([self.update, self.delete])()
        return f"WITH x AS ({body}) {second}"

    def _dml_scope(self, dml: str):
        words = dml.split()
        if dml.startswith("INSERT"):
            return [("t", words[2])]
        if dml.startswith("UPDATE"):
            return [("t", words[1])]
        if dml.startswith("DELETE"):
            return [("t", words[2])]
        return [("t", words[2])]
