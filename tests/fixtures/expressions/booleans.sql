-- a boolean in the select list (findings H.55, theme 2): the node kinds that are always
-- boolean (IS [NOT] NULL, IS [NOT] TRUE..., IS [NOT] DISTINCT FROM, EXISTS, AND, OR, NOT)
-- are read as predicates, NULL only when their truth is unknown
-- search_path: tree_map

-- name: null_test_value :many
-- expect: NN NN
-- note: x IS NULL and x IS NOT NULL are true or false, never NULL
-- witness: INSERT INTO parent (a, b) VALUES (1, NULL), (2, 3)
SELECT p.b IS NULL AS no_b, p.b IS NOT NULL AS has_b FROM parent p;

-- name: row_null_test_value :many
-- expect: NN
-- note: a row's IS NULL is true or false too (ROW(1, NULL) IS NULL is false)
-- witness: INSERT INTO parent (a, b) VALUES (1, NULL)
SELECT ROW(p.a, NULL) IS NULL AS r FROM parent p;

-- name: exists_value :many
-- expect: NN NN
-- note: EXISTS is true or false; NOT of it too
-- witness: INSERT INTO parent (a) VALUES (1); INSERT INTO child (a, c) VALUES (1, 2)
SELECT EXISTS (SELECT 1 FROM child c WHERE c.a = p.a) AS has_child, NOT EXISTS (SELECT 1) AS none FROM parent p;

-- name: distinct_value :many
-- expect: NN NN
-- note: IS [NOT] DISTINCT FROM compares NULLs as values: never NULL
-- witness: INSERT INTO parent (a, b) VALUES (1, NULL), (2, 2)
SELECT p.a IS DISTINCT FROM p.b AS differ, p.a IS NOT DISTINCT FROM p.b AS same FROM parent p;

-- name: boolean_test_value :many
-- expect: NN NN
-- note: IS TRUE and IS UNKNOWN are true or false, of a maybe NULL comparison too
-- witness: INSERT INTO parent (a, b) VALUES (1, NULL), (2, 3)
SELECT (p.b > 0) IS TRUE AS positive, (p.b > 0) IS UNKNOWN AS unknown FROM parent p;

-- name: not_is_true :many
-- expect: ⊤
-- note: IS TRUE is false on a NULL: its NOT keeps the NULLs beside the false ones
-- witness: INSERT INTO pz.t (id, c, s2, f, g, rn) VALUES (1, 1, 'x', false, true, ROW(1, 'y')), (2, 1, 'x', NULL, true, ROW(1, 'y'))
SELECT t.f FROM pz.t t WHERE NOT (t.f IS TRUE);

-- name: and_of_null_tests :many
-- expect: NN
-- note: an AND of tests that are never NULL is never NULL
-- witness: INSERT INTO parent (a, b, d) VALUES (1, NULL, 4), (2, 3, 4)
SELECT p.b IS NOT NULL AND p.d IS NULL AS r FROM parent p;

-- name: and_of_a_comparison :many
-- expect: ⊤
-- note: b > 0 is NULL when b is: NULL AND true is NULL, NULL AND false is false
-- witness: INSERT INTO parent (a, b, d) VALUES (1, NULL, NULL), (2, 3, NULL)
SELECT p.b > 0 AND p.d IS NULL AS r FROM parent p;

-- name: or_of_a_comparison :many
-- expect: ⊤
-- note: NULL OR true is true, NULL OR false NULL
-- witness: INSERT INTO parent (a, b, d) VALUES (1, NULL, NULL), (2, NULL, 4)
SELECT p.b > 0 OR p.d IS NULL AS r FROM parent p;

-- name: comparison_value :many
-- expect: ⊤
-- note: a comparison is an operator, its rule the function work's: NULL when an operand is
-- witness: INSERT INTO parent (a, b) VALUES (1, NULL), (2, 3)
SELECT p.b > 0 AS r FROM parent p;
