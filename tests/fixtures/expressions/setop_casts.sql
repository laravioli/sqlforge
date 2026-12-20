-- a set operation's branch of another type than its column: the planner casts it on top of
-- the branch (prepunion.c, generate_setop_tlist), after the branch's own work (an EXCEPT,
-- a nested UNION); the tree PostgreSQL prepares doesn't show that cast (findings H.70)
-- search_path: setop_casts

-- name: enum_branch_user_cast :many
-- expect: ⊤
-- note: 'x'::e1 is cast to e2 by g, which returns NULL: y, NULL
SELECT u.v FROM (SELECT 'y'::e2 AS v UNION ALL SELECT 'x'::e1) u;

-- name: row_branch_user_cast :many
-- expect: ⊤
-- note: ROW(1, 2)::big is cast to small by f, which returns NULL: (1), NULL
SELECT u.v FROM (SELECT ROW(1)::small AS v UNION ALL SELECT ROW(1, 2)::big) u;

-- name: row_branch_user_cast_field :many
-- expect: ⊤
-- note: a field of the same: 1, NULL (findings H.66)
SELECT (u.v).a FROM (SELECT ROW(1)::small AS v UNION ALL SELECT ROW(1, 2)::big) u;

-- name: nested_except_user_cast :many
-- expect: ⊤
-- note: the EXCEPT runs on e1 and keeps x, then the planner casts its output: NULL, y. Cast inside each branch, the EXCEPT would remove NULL against NULL and keep nothing
SELECT u.v FROM ((SELECT 'x'::e1 AS v EXCEPT SELECT 'z'::e1) UNION ALL SELECT 'y'::e2) u;

-- name: independent_casts :many
-- expect: ⊤
-- note: each column is cast on its own: k('p') is 'r', k('q') NULL, so the first branch's row passes the WHERE with b NULL: NULL, r
SELECT u.b FROM (SELECT 'p'::e3 AS a, 'q'::e3 AS b UNION ALL SELECT 'r'::e4, 'r'::e4) u WHERE u.a IS NOT NULL;

-- name: setop_in_with_query :many
-- expect: ⊤
-- note: the same cast in a WITH query's set operation: y, NULL
WITH w AS (SELECT 'y'::e2 AS v UNION ALL SELECT 'x'::e1) SELECT w.v FROM w;

-- name: domain_branch :many
-- expect: NN
-- note: code is a domain over text: under the text column it is relabeled (RelabelType), its NULL kept; code is NOT NULL
-- witness: INSERT INTO items (id, code) VALUES (1, 'a')
SELECT u.v FROM (SELECT i.code AS v FROM items i UNION ALL SELECT 'x'::text) u;

-- name: domain_branch_nullable :many
-- expect: ⊤
-- note: the same relabel keeps note's NULL
-- witness: INSERT INTO items (id, code) VALUES (1, 'a')
SELECT u.v FROM (SELECT i.note AS v FROM items i UNION ALL SELECT 'x'::text) u;

-- name: correlated_branch :many
-- expect: NN
-- note: a branch reading a column of the query around it (LATERAL), relabeled: o.code, NOT NULL, and 'x'
-- witness: INSERT INTO items (id, code) VALUES (1, 'a')
SELECT u.v FROM items o, LATERAL (SELECT o.code AS v UNION ALL SELECT 'x'::text) u;

-- name: correlated_branch_nullable :many
-- expect: ⊤
-- note: the same with o.note, nullable
-- witness: INSERT INTO items (id, code) VALUES (1, 'a')
SELECT u.v FROM items o, LATERAL (SELECT o.note AS v UNION ALL SELECT 'x'::text) u;

-- name: with_query_in_nested_branch :many
-- expect: NN
-- note: the EXCEPT is of type code, the UNION ALL of text: its output is relabeled, and its left branch reads the WITH query c of the statement
-- witness: INSERT INTO items (id, code) VALUES (1, 'a')
WITH c AS (SELECT code FROM items) SELECT u.v FROM ((SELECT code AS v FROM c EXCEPT SELECT 'zz'::code) UNION ALL SELECT 'x'::text) u;

-- name: grandchild_rows :many
-- expect: NN
-- note: the EXCEPT is of type grandchild, the UNION of child, the UNION ALL of parent: each output converted to the next by name (ConvertRowtypeExpr), a row read from a table is never NULL
-- witness: INSERT INTO grandchild (a, c) VALUES (1, 3); INSERT INTO child (a, c) VALUES (2, 4); INSERT INTO parent (a) VALUES (3)
SELECT u.x FROM (((SELECT gc AS x FROM grandchild gc EXCEPT SELECT gc FROM grandchild gc WHERE false) UNION SELECT ch FROM ONLY child ch) UNION ALL SELECT pa FROM ONLY parent pa) u;

-- name: grandchild_field_d :many
-- expect: ⊤
-- note: d is parent's field 3; the grandchild's and the child's field 3 is c, NOT NULL: read by name, d, maybe NULL
-- witness: INSERT INTO grandchild (a, c, d) VALUES (1, 3, 7); INSERT INTO parent (a) VALUES (3)
SELECT (u.x).d FROM (((SELECT gc AS x FROM grandchild gc EXCEPT SELECT gc FROM grandchild gc WHERE false) UNION SELECT ch FROM ONLY child ch) UNION ALL SELECT pa FROM ONLY parent pa) u;

-- name: grandchild_field_a :many
-- expect: NN
-- note: a is NOT NULL in the three tables (a NOT NULL is inherited)
-- witness: INSERT INTO grandchild (a, c) VALUES (1, 3); INSERT INTO child (a, c) VALUES (2, 4); INSERT INTO parent (a) VALUES (3)
SELECT (u.x).a FROM (((SELECT gc AS x FROM grandchild gc EXCEPT SELECT gc FROM grandchild gc WHERE false) UNION SELECT ch FROM ONLY child ch) UNION ALL SELECT pa FROM ONLY parent pa) u;

-- name: int_branch_under_bigint :many
-- expect: NN
-- note: int4 is cast to int8 by int8(int4), never NULL from a value; the engine reads a call as maybe NULL until the function work
SELECT u.v FROM (SELECT i.id AS v FROM items i UNION ALL SELECT '2'::bigint) u;

-- name: array_subquery_branch :many
-- expect: NN
-- note: both branches are int4[], so no cast at all; ARRAY(SELECT ...) is '{}' without a row, never NULL
SELECT u.v FROM (SELECT ARRAY(SELECT i.id FROM items i) AS v UNION ALL SELECT ARRAY[2]) u;
