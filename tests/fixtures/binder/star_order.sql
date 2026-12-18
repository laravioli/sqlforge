-- the order of the columns a * expands to. PostgreSQL's rule (parse_clause.c, the JoinExpr
-- branch of transformFromClauseItem): a USING join's columns are the merged ones, in the USING
-- list's order, then the left side's others, then the right side's; NATURAL's list is the common
-- names in the left side's order; FROM items left to right; a table's columns by attnum, dropped
-- ones skipped. cmp.t1, t2, t3: id, k, i1, i2, b1, b2, s1, s2, d1, d2
-- search_path: cmp, public

-- name: star_using_list_order :many
-- expect: NN NN NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤
-- witness: INSERT INTO t1 VALUES (1, 1, 1, NULL, true, NULL, 'a', NULL, '2024-01-01', NULL); INSERT INTO t2 VALUES (1, 1, 1, NULL, true, NULL, 'a', NULL, '2024-01-01', NULL)
-- note: the merged columns follow the USING list (k, id), not the table's order (id, k)
SELECT * FROM t1 JOIN t2 USING (k, id);

-- name: star_using_middle_column :many
-- expect: NN NN ⊤ ⊤ NN ⊤ NN ⊤ NN ⊤ NN
-- note: i1, third in t1, comes first; t1's others keep their order around the hole
SELECT * FROM t1 JOIN (SELECT s1 AS x, i1 FROM t2) AS s USING (i1);

-- name: star_natural_left_order :many
-- expect: NN NN NN ⊤
-- note: NATURAL's common names in the left side's order (k, id), not the right's (id, k)
SELECT * FROM (SELECT k, id, s1 FROM t1) AS a NATURAL JOIN (SELECT id, k, s2 FROM t2) AS b;

-- name: star_using_chain_moves_column :many
-- expect: NN NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ ⊤
-- witness: INSERT INTO t1 VALUES (1, 1, 1, NULL, true, NULL, 'a', NULL, '2024-01-01', NULL); INSERT INTO t2 VALUES (1, 1, 1, NULL, true, NULL, 'a', 'x', '2024-01-01', NULL); INSERT INTO t3 VALUES (7, 1, 1, NULL, true, NULL, 'x', NULL, '2024-01-01', NULL)
-- note: the second USING moves x, the last column of the first join, to the front
SELECT * FROM t1 JOIN (SELECT id, s2 AS x FROM t2) AS a USING (id) JOIN (SELECT s1 AS x, d2 AS y FROM t3) AS b USING (x);

-- name: star_using_right_side_a_join :many
-- expect: NN NN NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN
-- witness: INSERT INTO t3 VALUES (1, 1, 1, NULL, true, NULL, 'a', NULL, '2024-01-01', NULL); INSERT INTO t1 VALUES (1, 1, 1, NULL, true, NULL, 'a', NULL, '2024-01-01', NULL); INSERT INTO t2 VALUES (1, 1, 1, NULL, true, NULL, 'a', NULL, '2024-01-01', NULL)
-- note: the right side is a join: its own merged id first, then k is pulled out of its middle
SELECT * FROM t3 JOIN (t1 JOIN (SELECT id, s1 AS x FROM t2) AS a USING (id)) USING (k);

-- name: star_using_renamed :many
-- expect: NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤
-- note: alias column lists rename before USING compares names: a(x, y) and b(x) merge id as x
SELECT * FROM t1 AS a(x, y) JOIN t2 AS b(x) USING (x);

-- name: star_right_join_order :many
-- expect: ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤
-- note: RIGHT JOIN: the merged k is t2's, the order is still merged, left's others, right's
SELECT * FROM t1 RIGHT JOIN (SELECT k, s2 AS z FROM t2) AS r USING (k);

-- name: star_full_join_order :many
-- expect: ⊤ ⊤ ⊤
SELECT * FROM (SELECT i2 AS a, k FROM t1) AS l FULL JOIN (SELECT k, i2 AS b FROM t2) AS r USING (k);

-- name: star_side_and_join :many
-- expect: NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ NN NN ⊤ NN ⊤ NN ⊤ NN ⊤
-- note: t2.* is t2's own columns (its k included), then * the join's (k merged once)
SELECT t2.*, * FROM t1 RIGHT JOIN t2 USING (k);

-- name: star_over_duplicates :many
-- expect: NN NN NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN NN ⊤ NN ⊤ NN ⊤ NN ⊤
-- note: the subquery's * holds two of each name but k; the outer * reads them by position
SELECT s.* FROM (SELECT * FROM t1 JOIN t2 USING (k)) AS s;

-- name: star_with_renamed_using :many
-- expect: NN NN NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN
-- note: WITH c(x, k) renames the query's columns; USING (k) puts k first, c's x last
WITH c(x, k) AS (SELECT s1, k FROM t1) SELECT * FROM t2 JOIN c USING (k);

-- name: star_unnamed_subquery_using :many
-- expect: NN NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤
-- note: a subquery without alias (PostgreSQL 16+)
SELECT * FROM (SELECT d1, id FROM t1) JOIN t2 USING (id);

-- name: star_set_operation_using :many
-- expect: NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤
SELECT * FROM t1 JOIN t2 USING (id) UNION ALL SELECT * FROM t2 JOIN t1 USING (id);

-- name: star_several_items :many
-- expect: ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ ⊤
-- note: FROM items left to right, a join counting as one
SELECT * FROM (SELECT s2 AS q FROM t3) AS z, t1 LEFT JOIN (SELECT id, b2 AS w FROM t2) AS a USING (id);

-- name: star_dropped_column :many
-- expect: NN NN ⊤ ⊤
-- note: pz.td dropped its column gone (between a and b): * skips it, b comes after a
SELECT * FROM pz.td JOIN (SELECT b, c FROM pz.t1) AS t USING (b);
