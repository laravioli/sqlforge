"""Rows of shop that travel through scopes and come back as fields and tests."""

from __future__ import annotations

import random

PATH = ()


class Gen:
    def __init__(self, rng: random.Random):
        self.rng, self.n = rng, 0

    def name(self, p: str) -> str:
        self.n += 1
        return f"{p}{self.n}"

    def pick[T](self, *xs: T) -> T:
        return self.rng.choice(xs)

    def base(self):
        """a FROM item over a table: (sql, alias, scalar columns usable as fields)"""
        a = self.name("u")
        return self.pick(
            (
                f"shop.users {a}",
                a,
                [f"{a}.id", f"{a}.name", f"{a}.email", f"{a}.manager_id"],
            ),
            (f"shop.codes {a}", a, [f"{a}.code", f"{a}.n"]),
            (f"shop.notes {a}", a, [f"{a}.body", f"{a}.author_id"]),
        )

    def field(self, cols: list[str]) -> str:
        c = self.pick(*cols)
        return self.pick(
            c,
            c,
            c,
            "1",
            "NULL::int",
            f"COALESCE({c}::text, 'x')",
            f"CASE WHEN {c} IS NULL THEN 'n' END",
            f"({c} IS NULL)",
        )

    def record_item(self, depth: int):
        """a subquery whose row (its alias) is a record: (sql, alias, {column: its fields if a
        record column, else None})"""
        if depth <= 0:
            sql, a, cols = self.base()
            fields = {}
            for _ in range(self.rng.randint(1, 3)):
                fields[self.name("f")] = self.field(cols)
            where = ""
            if self.rng.random() < 0.3:
                where = f" WHERE {self.pick(*cols)} IS NOT NULL"
            if self.rng.random() < 0.2:  # aggregates
                c = self.pick(*cols)
                fields = {self.name("f"): "count(*)", self.name("f"): f"max({c})"}
                where = ""
            if self.rng.random() < 0.2 and "users" in sql:  # padded fields
                m = self.name("m")
                sql += f" LEFT JOIN shop.users {m} ON {m}.id = {a}.manager_id"
                cols = cols + [f"{m}.id", f"{m}.name"]
            sel = ", ".join(f"{e} AS {f}" for f, e in fields.items())
            s = self.name("s")
            return f"(SELECT {sel} FROM {sql}{where}) {s}", s, dict.fromkeys(fields)
        inner, ia, ifields = self.record_item(depth - 1)
        r = self.name("r")
        kind = self.rng.randint(0, 4)
        w = self.name("w")
        rec = {r: list(ifields)}
        if kind == 0:  # the row one scope up, with a field beside it
            f = self.pick(*[k for k, v in ifields.items() if v is None] or [None])
            if f is None:
                return f"(SELECT {ia} AS {r} FROM {inner}) {w}", w, rec
            return (
                f"(SELECT {ia} AS {r}, {ia}.{f} AS {f} FROM {inner}) {w}",
                w,
                {**rec, f: None},
            )
        if kind == 1:  # a UNION ALL of the row with the same subquery's (same types)
            return (
                f"(SELECT {ia} AS {r} FROM {inner} UNION ALL SELECT {ia} FROM {inner}) {w}",
                w,
                rec,
            )
        if kind == 2:  # LEFT JOIN LATERAL: padded rows
            x = self.name("x")
            return (
                (
                    f"(SELECT {ia} AS {r} FROM shop.users {x} LEFT JOIN LATERAL "
                    f"(SELECT * FROM {inner} LIMIT 1) {ia} ON true) {w}"
                ),
                w,
                rec,
            )
        if kind == 3:  # CASE / COALESCE of the row with itself or NULL
            e = self.pick(
                f"COALESCE({ia}, {ia})",
                f"CASE WHEN true THEN {ia} END",
                f"CASE WHEN random() < 2 THEN {ia} ELSE NULL END",
            )
            return f"(SELECT {e} AS {r} FROM {inner}) {w}", w, rec
        return f"(SELECT {ia} AS {r} FROM {inner} WHERE NOT ({ia} IS NULL)) {w}", w, rec

    def query(self) -> str:
        depth = self.rng.randint(1, 3)
        item, a, cols = self.record_item(depth)
        sel = [f"{a}.{c}" for c in cols]
        # the fields of the records it exposes, one level (PostgreSQL resolves no deeper)
        for c, fields in cols.items():
            for f in fields or []:
                if self.rng.random() < 0.8:
                    sel.append(f"({a}.{c}).{f}")
            if fields and self.rng.random() < 0.5:
                sel.append(f"({a}.{c}) IS NULL")
        where = ""
        if self.rng.random() < 0.4:
            c = self.pick(*cols)
            where = self.pick(
                f" WHERE {a}.{c} IS NULL",
                f" WHERE NOT ({a}.{c} IS NULL)",
                f" WHERE {a}.{c} IS NOT NULL",
            )
        return f"SELECT {', '.join(sel)} FROM {item}{where}"


def generate(seed: int, n: int) -> list[str]:
    rng = random.Random("shop_scopes:" + str(seed))
    return [q for q in (Gen(rng).query() for _ in range(n)) if "--" not in q]
