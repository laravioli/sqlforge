-- x op ANY|ALL (array), x IN (...), x op ANY|ALL (SELECT ...) and row comparisons, for a
-- btree comparison (findings2 O3): a NULL array NULL, an empty one false (ANY) or true
-- (ALL) whatever x (ExecEvalScalarArrayOp); a subquery's rows combined the same way, no
-- row false (ANY), true (ALL) or NULL (ROWCOMPARE) (ExecScanSubPlan); rows compared pair
-- by pair, the first unequal pair deciding (EEOP_ROWCOMPARE_STEP)

-- name: in_list_filter :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a IN (1, 2);

-- name: in_list_values :many
-- expect: ⊤ NN ⊤
-- note: c is NOT NULL: c IN (1, 2) is true or false; c IN (1, NULL) is NULL when c isn't 1
SELECT t.a IN (1, 2) AS i, t.c IN (1, 2) AS ic, t.c IN (1, NULL) AS inull FROM pz.t t;

-- name: not_in_list_filter :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a NOT IN (1, 2);

-- name: any_empty_array :many
-- expect: NN NN
-- note: ANY over no element is false, ALL true, whatever x
SELECT t.a = ANY (ARRAY[]::int[]) AS any_none, t.a = ALL (ARRAY[]::int[]) AS all_none
FROM pz.t t;

-- name: any_array_column_filter :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a = ANY (t.arr);

-- name: any_array_column_value :many
-- expect: ⊤
-- note: the array's elements are unseen: one may be NULL, the array itself too
SELECT t.c = ANY (t.arr) AS v FROM pz.t t;

-- name: any_param_filter :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a = ANY (:ids);

-- name: in_subquery_filter :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a IN (SELECT u.a FROM pz.u u);

-- name: in_subquery_correlated :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a IN (SELECT u.a FROM pz.u u WHERE u.id = t.id);

-- name: in_subquery_never_null :many
-- expect: NN
-- note: c and u.id are NOT NULL: x IN (SELECT ...) is true or false, false over no row
SELECT t.c IN (SELECT u.id FROM pz.u u) AS v FROM pz.t t;

-- name: in_subquery_maybe_null :many
-- expect: ⊤
-- note: a NULL u.a and no match give NULL
SELECT t.c IN (SELECT u.a FROM pz.u u) AS v FROM pz.t t;

-- name: not_in_empty_subquery :many
-- expect: ⊤
-- note: x NOT IN (SELECT ...) over no row is true, for a NULL x too
-- witness: INSERT INTO pz.t (id, a, c, s2, g, rn) VALUES (1, NULL, 1, 'x', true, ROW(1, 'y')), (2, 5, 1, 'x', true, ROW(1, 'y'))
SELECT t.a FROM pz.t t WHERE t.a NOT IN (SELECT u.id FROM pz.u u);

-- name: all_subquery_filter :many
-- expect: ⊤
-- note: ALL over no row is true, for a NULL t.a too
-- witness: INSERT INTO pz.t (id, a, c, s2, g, rn) VALUES (1, NULL, 1, 'x', true, ROW(1, 'y')), (2, 5, 1, 'x', true, ROW(1, 'y'))
SELECT t.a FROM pz.t t WHERE t.a > ALL (SELECT u.id FROM pz.u u);

-- name: in_subquery_order_by :many
-- expect: NN
-- note: the ORDER BY column is a junk entry after the compared one
SELECT t.a FROM pz.t t WHERE t.a IN (SELECT u.a FROM pz.u u ORDER BY u.id);

-- name: two_sublinks_one_param :many
-- expect: NN
-- note: both tests read their subquery's column as the same param (PARAM_SUBLINK 1): two
-- subqueries, two values. t.a = 1 is in (SELECT 1), and not equal to all of (SELECT 2)
-- witness: INSERT INTO pz.t (id, a, c, s2, g, rn) VALUES (1, 1, 1, 'x', true, ROW(1, 'y'))
SELECT t.a FROM pz.t t WHERE t.a IN (SELECT 1) AND NOT (t.a = ALL (SELECT 2));

-- name: row_in_subquery :many
-- expect: NN NN
SELECT t.a, t.b FROM pz.t t WHERE (t.a, t.b) IN (SELECT u.a, u.id FROM pz.u u);

-- name: rowcompare_subquery_value :many
-- expect: ⊤
-- note: (x, y) < (SELECT ...) is NULL over no row
SELECT (t.c, t.id) < (SELECT u.id, u.id FROM pz.u u ORDER BY u.id LIMIT 1) AS v FROM pz.t t;

-- name: rowcompare_subquery_filter :many
-- expect: NN
-- note: a NULL t.a makes the first pair NULL
SELECT t.a FROM pz.t t
WHERE (t.a, t.c) < (SELECT u.id, u.id FROM pz.u u ORDER BY u.id LIMIT 1);

-- name: row_compare_filter :many
-- expect: NN ⊤
-- note: a NULL a gives NULL; b is read only when a = c
SELECT t.a, t.b FROM pz.t t WHERE (t.a, t.b) < (t.c, t.id);

-- name: row_compare_self :many
-- expect: NN NN
-- note: every pair equal: <= is true, < false
SELECT (t.c, t.id) <= (t.c, t.id) AS le, (t.c, t.id) < (t.c, t.id) AS lt FROM pz.t t;
