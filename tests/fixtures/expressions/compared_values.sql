-- NULLIF, CASE x WHEN v and IS DISTINCT FROM with PostgreSQL's own = (a btree comparison):
-- NULL exactly when an operand is, reflexive, and one fact for a pair of expressions
-- whichever side each is on, in one family's order under one collation (findings2 K)

-- name: distinct_columns :many
-- expect: NN
-- note: two values are distinct or not, never NULL: int's = never gives NULL on values
SELECT t.i IS DISTINCT FROM t.id AS d FROM user_eq.t t;

-- name: case_when_self :many
-- expect: NN
-- note: t.i = t.i is true on a value; a NULL t.i takes the ELSE
SELECT CASE t.i WHEN t.i THEN 1 ELSE 2 END AS r FROM user_eq.t t;

-- name: nullif_then_case_swapped :many
-- expect: NN
-- note: past the first WHEN, t.i is a value and t.i = t.id false, or t.id is NULL: the
-- inner t.id = t.i (the same pair, sides swapped) is never true, 2
SELECT CASE WHEN NULLIF(t.i, t.id) IS NULL THEN 1
            ELSE CASE t.id WHEN t.i THEN NULL ELSE 2 END END AS r
FROM user_eq.t t;

-- name: nullif_case_two_collations :many
-- expect: ⊤
-- note: 'a' and 'A' differ under the database's collation and are equal under user_eq.ci:
-- the two = are two orders, so the inner arm can be taken
-- witness: INSERT INTO user_eq.t (id, s, s2) VALUES (1, 'a', 'A'), (2, 'a', NULL)
SELECT CASE WHEN NULLIF(t.s, t.s2) IS NULL THEN 1
            ELSE CASE t.s2 WHEN t.s COLLATE user_eq.ci THEN NULL ELSE 2 END END AS r
FROM user_eq.t t;
