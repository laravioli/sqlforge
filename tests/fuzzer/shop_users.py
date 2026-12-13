"""users rows and arrays of them nested through subqueries, views and set operations."""

from __future__ import annotations

import random
from collections.abc import Mapping

PATH = ()

ROW, ARR = "row", "arr"  # a users value (maybe a real row), an array of them
# a FROM item: (sql, alias, {column: kind}); kind ROW, ARR or ("rec", {field: kind})
Item = tuple[str, str, Mapping[str, object]]


class Gen:
    def __init__(self, rng: random.Random):
        self.rng, self.n = rng, 0

    def name(self, p: str) -> str:
        self.n += 1
        return f"{p}{self.n}"

    def pick[T](self, *xs: T) -> T:
        return self.rng.choice(xs)

    # FROM items: (sql, alias, {column: kind}); kind ROW, ARR or ("rec", {field: kind})
    def item(self, depth: int, outer: list):
        r = self.rng.random()
        if depth <= 0 or r < 0.35:
            a = self.name("u")
            return self.pick(
                (f"shop.users {a}", a, {"": ROW}),  # "": the whole row
                (f"shop.teams {a}", a, {"lead": ROW, "members": ARR}),
                (f"shop.user_rows {a}", a, {"user_row": ROW}),
                (f"shop.user_mails {a}", a, {"user_row": ROW}),
                (f"shop.mailed_rows {a}", a, {"user_row": ROW}),
                (f"shop.user_lists {a}", a, {"everyone": ARR}),
                (f"shop.leads {a}", a, {"lead": ROW}),
            )
        inner = self.item(depth - 1, outer)
        cols = {}
        exprs = []
        for _ in range(self.rng.randint(1, 3)):
            c = self.name("c")
            kind = self.pick(ROW, ROW, ARR, "rec")
            if kind == "rec" and self.whole(inner):
                exprs.append(f"{inner[1]} AS {c}")
                cols[c] = ("rec", inner[2])
                continue
            kind = ROW if kind == "rec" else kind
            exprs.append(f"{self.expr(kind, [inner, *outer], depth - 1)} AS {c}")
            cols[c] = kind
        a = self.name("d")
        where = (
            f" WHERE {self.pred([inner, *outer], depth - 1)}"
            if self.rng.random() < 0.3
            else ""
        )
        sql = f"(SELECT {', '.join(exprs)} FROM {inner[0]}{where}) {a}"
        return sql, a, cols

    def whole(self, it: Item) -> bool:
        return not it[0].startswith("shop.") or "" in it[2]

    def refs(self, kind: object, items: list[Item]):
        """the columns (and whole rows) of these items that have this kind"""
        out = []
        for sql, a, cols in items:
            for c, k in cols.items():
                ref = a if c == "" else f"{a}.{c}"
                if k == kind:
                    out.append(ref)
                elif isinstance(k, tuple):  # a record column: its fields
                    out += [
                        f"({ref}).{f}" for f, fk in k[1].items() if fk == kind and f
                    ]
        return out

    def expr(self, kind: str, items: list, depth: int) -> str:
        refs = self.refs(kind, items)
        r = self.rng.random()
        if depth <= 0 or r < 0.3:
            if refs and self.rng.random() < 0.8:
                return self.pick(*refs)
            return self.leaf(kind)
        sub = lambda: self.expr(kind, items, depth - 1)
        if kind == ROW:
            choice = self.rng.randint(0, 9)
            if choice == 0:
                return f"COALESCE({sub()}, {sub()})"
            if choice == 1:
                return f"NULLIF({sub()}, {sub()})"
            if choice == 2:
                return f"CASE WHEN {self.pred(items, depth - 1)} THEN {sub()} ELSE {sub()} END"
            if choice == 3:
                it = self.item(depth - 1, items)
                return f"(SELECT {self.expr(ROW, [it, *items], depth - 1)} FROM {it[0]} LIMIT 1)"
            if choice == 4:
                return f"({self.expr(ARR, items, depth - 1)})[{self.pick(1, 2)}]"
            if choice == 5:
                return f"({sub()})::shop.users"
            if choice == 6:
                return f"({sub()})::text::shop.users"
            if choice == 7:
                return f"GREATEST({sub()}, {sub()})"
            return self.pick(*refs) if refs else self.leaf(kind)
        choice = self.rng.randint(0, 8)
        if choice == 0:
            it = self.item(depth - 1, items)
            order = (
                f" ORDER BY {self.expr(ROW, [it, *items], 0)}"
                if self.rng.random() < 0.3
                else ""
            )
            return f"ARRAY(SELECT {self.expr(ROW, [it, *items], depth - 1)} FROM {it[0]}{order})"
        if choice == 1:
            return (
                f"ARRAY[{sub_row(self, items, depth)}, {sub_row(self, items, depth)}]"
            )
        if choice == 2:
            it = self.item(depth - 1, items)
            e = self.expr(ROW, [it], depth - 1)
            agg = self.pick(
                f"array_agg({e})",
                f"array_agg(DISTINCT {e})",
                f"array_agg({e} ORDER BY {e})",
            )
            filt = (
                f" FILTER (WHERE {self.pred([it], 0)})"
                if self.rng.random() < 0.3
                else ""
            )
            return f"(SELECT {agg}{filt} FROM {it[0]})"
        if choice == 3:
            return f"COALESCE({sub()}, {self.pick(chr(39) + '{}' + chr(39), 'ARRAY[]::shop.users[]', sub())})"
        if choice == 4:
            return f"NULLIF({sub()}, '{{}}')"
        if choice == 5:
            return f"({sub()})[1:2]"
        if choice == 6:
            return (
                f"CASE WHEN {self.pred(items, depth - 1)} THEN {sub()} ELSE {sub()} END"
            )
        return self.pick(*refs) if refs else self.leaf(kind)

    def leaf(self, kind: str) -> str:
        if kind == ROW:
            return self.pick(
                "ROW(1, NULL, NULL, NULL)::shop.users",
                "'(1,,,)'::shop.users",
                "NULL::shop.users",
                "'(2,bob,b@x,1)'::shop.users",
            )
        return self.pick(
            "'{}'::shop.users[]", "ARRAY['(1,,,)'::shop.users]", "NULL::shop.users[]"
        )

    def pred(self, items: list, depth: int) -> str:
        e = self.expr(ROW, items, max(depth, 0))
        return self.pick(
            f"{e} IS NULL",
            f"NOT ({e} IS NULL)",
            f"{e} IS NOT NULL",
            f"({e}).id > 1",
            f"({e}).email IS NULL",
        )

    def query(self) -> str:
        depth = self.rng.randint(1, 3)
        it = self.item(depth, [])
        items = [it]
        frm = it[0]
        if self.rng.random() < 0.3:
            j = self.item(depth - 1, [it])
            frm += self.pick(
                f" LEFT JOIN LATERAL {j[0]} ON true"
                if not j[0].startswith("shop.")
                else f" LEFT JOIN {j[0]} ON true",
                f", {j[0]}",
            )
            items.append(j)
        sel = []
        for _ in range(self.rng.randint(1, 3)):
            k = self.pick(ROW, ROW, ARR, "dot", "elem", "rec", "recs")
            derived = [i for i in items if not i[0].startswith("shop.")]
            if k == "rec" and derived:  # a record whose fields hold rows or arrays
                sel.append(self.pick(*derived)[1])
            elif k == "recs":  # an array of such records
                d = self.item(max(depth - 1, 1), items)
                if d[0].startswith("shop."):
                    d = self.item(1, items)
                sel.append(
                    f"(SELECT array_agg({d[1]}) FROM {d[0]})"
                    if not d[0].startswith("shop.")
                    else self.expr(ARR, items, depth)
                )
            elif k in ("rec", "recs"):
                sel.append(self.expr(ROW, items, depth))
            elif k == "dot":
                sel.append(
                    f"({self.expr(ROW, items, depth)}).{self.pick('name', 'email', 'id')}"
                )
            elif k == "elem":
                sel.append(
                    f"(({self.expr(ARR, items, depth)})[1]).{self.pick('name', 'id')}"
                )
            else:
                sel.append(self.expr(k, items, depth))
        where = f" WHERE {self.pred(items, depth)}" if self.rng.random() < 0.4 else ""
        q = f"SELECT {', '.join(sel)} FROM {frm}{where}"
        if self.rng.random() < 0.15 and len(sel) == 1:
            other = Gen(self.rng)
            other.n = self.n + 100
            o = other.item(1, [])
            q += f" {self.pick('UNION ALL', 'INTERSECT', 'EXCEPT')} SELECT {other.expr(ARR if 'ARRAY' in sel[0] or 'array' in sel[0] else ROW, [o], 1)} FROM {o[0]}"
        return q


def sub_row(g: Gen, items: list[Item], depth: int) -> str:
    return g.expr(ROW, items, depth - 1)


def generate(seed: int, n: int) -> list[str]:
    rng = random.Random("shop_users:" + str(seed))
    return [q for q in (Gen(rng).query() for _ in range(n)) if "--" not in q]
