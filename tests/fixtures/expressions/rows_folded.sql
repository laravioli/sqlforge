-- ROW(...)::t where t has a dropped attribute, over columns the planner turns into
-- constants first: it pulls up a subquery, a WITH query or a single-row VALUES before
-- eval_const_expressions folds the ROW (subquery_planner). The folded row value's IS NOT
-- NULL skips the dropped attribute: true, where a base table's columns split the test per
-- argument, and the NULL at the dropped attribute makes it false (findings H.57, H.79)
-- search_path: tree_map

-- name: row_gone_subquery_pulled_up :many
-- expect: NN
-- note: the subquery's columns become the constants 1 and 2, the ROW folds, IS NOT NULL is true: a row (claimed ⊥ before: unsound)
-- witness:
SELECT s.a FROM (SELECT 1 AS a, 2 AS b) s WHERE ROW(s.a, s.b)::last_gone IS NOT NULL;

-- name: row_gone_with_pulled_up :many
-- expect: NN
-- note: a WITH query read once is inlined, then pulled up the same way
-- witness:
WITH c AS (SELECT 1 AS a, 2 AS b) SELECT c.a FROM c WHERE ROW(c.a, c.b)::last_gone IS NOT NULL;

-- name: row_gone_values_pulled_up :many
-- expect: NN
-- note: a single-row VALUES is pulled up the same way
-- witness:
SELECT v.a FROM (VALUES (1, 2)) v (a, b) WHERE ROW(v.a, v.b)::mid_gone IS NOT NULL;

-- name: row_gone_case_pulled_up :many
-- expect: NUL
-- note: IS NOT NULL is true, so the CASE gives its THEN, NULL (claimed NN before: unsound)
-- witness:
SELECT CASE WHEN ROW(s.a, s.b)::last_gone IS NOT NULL THEN NULL ELSE 1 END AS v FROM (SELECT 1 AS a, 2 AS b) s;
