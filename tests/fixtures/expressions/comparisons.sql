-- a comparison whose operator is a btree comparison or its negator (findings2 O2): NULL
-- exactly when an operand is, so a filter keeps no NULL of what it compares, and one fact
-- per pair of expressions in its family's order under one collation, whichever side each
-- is on

-- name: where_eq_columns :many
-- expect: NN NN
SELECT t.a, t.b FROM pz.t t WHERE t.a = t.b;

-- name: where_gt_constant :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a > 0;

-- name: where_between :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a BETWEEN 1 AND 10;

-- name: where_not_equal :many
-- expect: NN NN
-- note: <> is the negator of int's =: NULL exactly when an operand is
SELECT t.a, t.b FROM pz.t t WHERE t.a <> t.b;

-- name: join_on_eq :many
-- expect: NN
SELECT u.a FROM pz.t t JOIN pz.u u ON u.a = t.a;

-- name: comparison_values :many
-- expect: NN ⊤ NN
-- note: as a value, NULL exactly when an operand is
SELECT t.c = t.id AS eq, t.a < t.b AS lt, t.s2 >= 'm' AS ge FROM pz.t t;

-- name: trichotomy_swapped :many
-- expect: NN
-- note: of a < b, b < a and a = b exactly one is true on two values, whichever side each
-- operand is on
SELECT CASE WHEN t.a < t.b THEN 1 WHEN t.b < t.a THEN 2 WHEN t.a = t.b THEN 3 END AS r
FROM pz.t t WHERE t.a IS NOT NULL AND t.b IS NOT NULL;

-- name: contradiction_swapped :many
-- expect: ⊥
-- note: a < b and b < a are never both true
SELECT t.id FROM pz.t t WHERE t.a < t.b AND t.b < t.a;

-- name: le_both_ways :many
-- expect: NN
-- note: a <= b and b <= a on two values is a = b: the CASE takes its arm
-- witness: INSERT INTO pz.t (id, a, b, c, s2, g, rn) VALUES (1, 2, 2, 1, 'x', true, ROW(1, 'y'))
SELECT CASE WHEN t.a = t.b THEN 1 END AS r FROM pz.t t WHERE t.a <= t.b AND t.b <= t.a;

-- name: two_collations :many
-- expect: NN
-- note: under user_eq.ci 'a' and 'A' are equal, under the database's collation they differ:
-- two orders, so the filter can hold
-- witness: INSERT INTO user_eq.t (id, s, s2) VALUES (1, 'a', 'A')
SELECT t.id FROM user_eq.t t WHERE NOT (t.s = t.s2) AND t.s = t.s2 COLLATE user_eq.ci;

-- name: collate_on_either_side :many
-- expect: NN
-- note: the collation is the comparison's, whichever side writes it: one pair, one fact
SELECT CASE WHEN t.s COLLATE "C" < t.s2 THEN 1 END AS r
FROM pz.t t WHERE t.s < t.s2 COLLATE "C";
