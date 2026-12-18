-- PostgreSQL's name resolution rules, one query each. cmp.t1, t2, t3 have the same columns:
-- id, k, i1, i2, b1, b2, s1, s2, d1, d2 (id, i1, b1, s1, d1 NOT NULL)
-- search_path: cmp, public

-- name: using_inner :many
-- expect: NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤
-- note: a USING column is merged once: read unqualified and first in *
SELECT * FROM t1 JOIN t2 USING (id);

-- name: using_left :many
-- expect: NN ⊤ ⊤
-- note: LEFT JOIN: the merged column is the left one, never NULL-extended
SELECT id, t2.id AS right_id, t2.k FROM t1 LEFT JOIN t2 USING (id);

-- name: using_right :many
-- expect: NN ⊤ ⊤
-- note: RIGHT JOIN: the merged column is the right one
SELECT id, t1.id AS left_id, t1.k FROM t1 RIGHT JOIN t2 USING (id);

-- name: using_full :many
-- expect: NN ⊤ ⊤
-- note: FULL JOIN: the merged column is COALESCE(left, right)
SELECT id, t1.k, t2.k FROM t1 FULL JOIN t2 USING (id);

-- name: using_two_columns :many
-- expect: NN NN NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤
-- witness: INSERT INTO t1 VALUES (1, 1, 1, NULL, true, NULL, 'a', NULL, '2024-01-01', NULL); INSERT INTO t2 VALUES (1, 1, 1, NULL, true, NULL, 'a', NULL, '2024-01-01', NULL)
SELECT * FROM t1 JOIN t2 USING (id, k);

-- name: using_chain :many
-- expect: NN ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤
-- note: the second USING reads the first join's merged column, COALESCE(t1.id, t2.id)
SELECT * FROM t1 FULL JOIN t2 USING (id) FULL JOIN t3 USING (id);

-- name: using_of_a_subquery :many
-- expect: NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN
SELECT * FROM t1 JOIN (SELECT id, s1 AS name FROM t2) AS s USING (id);

-- name: natural_join :many
-- expect: NN NN NN NN ⊤ NN ⊤ NN NN ⊤
-- witness: INSERT INTO t1 VALUES (1, 1, 1, NULL, true, NULL, 'a', 'x', '2024-01-01', NULL); INSERT INTO t1 VALUES (2, 1, 1, 5, true, false, 'a', 'x', '2024-01-01', '2024-01-01'); INSERT INTO t2 VALUES (1, 1, 1, NULL, true, NULL, 'a', 'x', '2024-01-01', NULL); INSERT INTO t2 VALUES (2, 1, 1, NULL, true, NULL, 'a', 'x', '2024-01-01', NULL)
-- note: the common columns id, k and s2 are equal, so not NULL
-- note: NATURAL: the columns both sides have, in the left side's order
SELECT * FROM t1 NATURAL JOIN (SELECT id, k, s2 FROM t2) AS s;

-- name: natural_renamed :many
-- expect: NN ⊤
-- note: an alias column list renames a side's columns before NATURAL compares names
SELECT * FROM (SELECT id, k FROM t1) AS a(x) NATURAL LEFT JOIN (SELECT id, k FROM t2) AS b(x);

-- name: star_of_a_using_side :many
-- expect: NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN
-- note: t1.* is t1's own columns, its USING column included
SELECT t1.*, t2.s1 AS other FROM t1 JOIN t2 USING (id);

-- name: lateral_sees_left :many
-- expect: NN NN
-- note: a LATERAL subquery sees the FROM items on its left
SELECT t1.id, x.n FROM t1, LATERAL (SELECT t2.k AS n FROM t2 WHERE t2.k = t1.k) AS x;

-- name: lateral_in_a_join :many
-- expect: NN ⊤
-- note: on a JOIN's right side, LATERAL sees the left side
SELECT t1.id, x.k FROM t1 LEFT JOIN LATERAL (SELECT t2.k FROM t2 WHERE t2.id = t1.id) AS x ON true;

-- name: lateral_beyond_its_join :many
-- expect: NN ⊤
-- note: LATERAL sees every item on its left, beyond the join it is in
SELECT t3.id, x.k FROM t3, t1 JOIN LATERAL (SELECT t2.k FROM t2 WHERE t2.id = t3.id) AS x ON true;

-- name: inner_name_first :many
-- expect: NN
-- note: k in the subquery is t2's (the innermost level first); t1.k is the outer one
SELECT t1.id FROM t1 WHERE EXISTS (SELECT 1 FROM t2 WHERE t2.i1 = t1.i1 AND k IS NOT NULL);

-- name: outer_name :many
-- expect: NN
-- note: y is a column of fz.u only: the subquery reads the outer level
SELECT u.id FROM fz.u AS u WHERE EXISTS (SELECT 1 FROM fz.t AS t WHERE t.x = y);

-- name: outer_name_two_levels :many
-- expect: NN
SELECT u.id FROM fz.u AS u
WHERE EXISTS (SELECT 1 FROM fz.t AS t WHERE EXISTS (SELECT 1 FROM t2 WHERE t2.k = y AND t2.i1 = t.id));

-- name: correlated_in_select_list :many
-- expect: NN ⊤
SELECT t1.id, (SELECT t2.s1 FROM t2 WHERE t2.id = t1.id) AS other FROM t1;

-- name: in_subquery :many
-- expect: NN
SELECT t1.id FROM t1 WHERE t1.k IN (SELECT k FROM t2 WHERE t2.i1 = t1.i1);

-- name: column_before_row :many
-- expect: ⊤
-- note: x is the column fz.t.x: a column name comes before the whole row of the alias x
-- note: an unqualified name is a column before a FROM item's whole row: x is fz.t's column
SELECT x FROM fz.t, (SELECT 1 AS a) AS x;

-- name: whole_row :many
-- expect: NN@fz.u
-- note: an alias alone is its whole row
SELECT u FROM fz.u AS u;

-- name: field_of_a_column :many
-- expect: ⊤ ⊤ ⊤
-- note: a field of a composite column is written (c).f (c.f would be table c's column f)
SELECT (t.p).name, (t.p).home.zip, (t.a).street FROM fz.t AS t;

-- name: field_of_a_row :many
-- expect: NN
-- note: (u).y is the row u's column y
SELECT (u).y FROM fz.u AS u;

-- name: schema_table_column :many
-- expect: NN
-- note: schema.table.column reads a table written without alias
SELECT fz.u.y FROM fz.u;

-- name: schema_table_column_through_path :many
-- expect: ⊤
-- note: ... and a table the search path found (cmp is on it)
SELECT cmp.t1.k FROM t1;

-- name: cte_order :many
-- expect: ⊤
-- note: a WITH query sees the ones before it
WITH a AS (SELECT id, k FROM t1), b AS (SELECT a.k FROM a) SELECT * FROM b;

-- name: cte_hides_a_table :many
-- expect: NN
-- note: a WITH query named like a table hides it
WITH t2 AS (SELECT id, s1 AS k FROM t1) SELECT t2.k FROM t2;

-- name: cte_hides_an_outer_one :many
-- expect: NN NN
-- note: a WITH inside a subquery hides an outer one of the same name
WITH w AS (SELECT 1 AS v) SELECT (SELECT s.v FROM (WITH w AS (SELECT 2 AS v) SELECT v FROM w) AS s), v FROM w;

-- name: cte_read_twice :many
-- expect: NN ⊤
-- note: one WITH query read twice: bound once, two items
WITH w AS (SELECT id, k FROM t1) SELECT x.id, y.k FROM w AS x JOIN w AS y ON x.id = y.id;

-- name: cte_column_list :many
-- expect: NN ⊤
-- note: WITH c(a, b) renames the query's columns
WITH c(a, b) AS (SELECT id, k FROM t1) SELECT a, b FROM c;

-- name: alias_column_list :many
-- expect: NN ⊤ NN
-- note: t AS x(a) renames the first column only
SELECT a, k, x.s1 FROM t1 AS x(a);

-- name: duplicate_names :many
-- expect: NN ⊤
-- note: a name written twice in a select list: * reads both columns
SELECT * FROM (SELECT id, k AS id FROM t1) AS s;

-- name: duplicate_names_of_a_join :many
-- expect: NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN ⊤
-- note: * over a join without USING: both sides' columns, the same names twice
SELECT * FROM t1 JOIN t2 ON t1.id = t2.id;

-- name: subquery_without_alias :many
-- expect: ⊤
-- note: PostgreSQL 16 allows a FROM subquery without alias
SELECT k FROM (SELECT k FROM t1);

-- name: set_operation_names :many
-- expect: NN ⊤
-- note: a set operation's columns are named by its left SELECT
SELECT * FROM (SELECT id, k FROM t1 UNION ALL SELECT id, i2 FROM t2) AS s;

-- name: output_names :many
-- expect: ⊤ ⊤ ⊤ ⊤ NN ⊤ NN[⊤] ⊤ NN
-- note: names PostgreSQL gives items written without AS, the binder must give the same
SELECT t1.k, (t1.k), t1.k::text, CASE WHEN t1.b1 THEN 1 END, COALESCE(t1.k, 0), t1.k + 1, ARRAY[t1.k], (SELECT t2.s1 FROM t2 WHERE t2.id = t1.id), EXISTS (SELECT 1 FROM t2) FROM t1;
