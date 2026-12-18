-- VALUES as PostgreSQL analyses it (transformValuesClause, analyze.c): a query of one FROM item
-- holding the rows, read by a select list column1..N; in FROM it is a subquery, in a set
-- operation an arm; its rows see the queries around only (FROM users u, LATERAL (VALUES (u.id))).
-- A row's columns stay together: an engine takes one of the rows, as UNION ALL takes one of its
-- sides.
-- users: id NN, name NN, email ⊤, manager_id ⊤, bio ⊤, age ⊤. orders: id NN, total ⊤.

-- name: vl_statement :many
-- expect: NN NN
VALUES (1, 'a'), (2, 'b');

-- name: vl_null_rows :many
-- expect: ⊤ ⊤
VALUES (1, NULL), (NULL, 2);

-- name: vl_rows_together :many
-- expect: NN
-- note: b is NULL in the first row only, where a is 1
SELECT v.a FROM (VALUES (1, NULL), (NULL, 2)) AS v(a, b) WHERE v.b IS NULL;

-- name: vl_never_both_null :many
-- expect: NN
-- note: no row has both columns NULL
SELECT COALESCE(v.a, v.b) AS c FROM (VALUES (1, NULL), (NULL, 2)) AS v(a, b);

-- name: vl_alias_partial :many
-- expect: NN NUL NN
-- note: the alias names the first column only: a, column2, column3
SELECT * FROM (VALUES (1, NULL, 'x')) AS v(a);

-- name: vl_lateral :many
-- expect: NN ⊤
SELECT u.id, v.x FROM users u, LATERAL (VALUES (u.id), (u.manager_id)) AS v(x);

-- name: vl_lateral_where :many
-- expect: NN
-- note: name is NOT NULL, bio is kept NOT NULL by the WHERE
SELECT v.x FROM users u, LATERAL (VALUES (u.name), (u.bio)) AS v(x) WHERE u.bio IS NOT NULL;

-- name: vl_lateral_star :many
-- expect: NN ⊤
SELECT v.* FROM users u, LATERAL (VALUES (u.id, u.bio)) AS v;

-- name: vl_lateral_left_join :many
-- expect: NN ⊤
-- witness: INSERT INTO users (id, name, age) VALUES (1, 'a', 40)
-- note: the LEFT JOIN pads v when its ON fails
SELECT u.id, v.x FROM users u LEFT JOIN LATERAL (VALUES (u.id)) AS v(x) ON u.age > 30;

-- name: vl_scalar_correlated :many
-- expect: NN NN
-- note: a VALUES subquery always has its row (not a scalar subquery maybe empty)
SELECT u.id, (VALUES (u.name)) AS n FROM users u;

-- name: vl_arm_right :many
-- expect: ⊤
SELECT u.id AS x FROM users u UNION ALL VALUES (NULL::bigint);

-- name: vl_arm_left :many
-- expect: NN
-- note: named column1, after the leftmost arm
VALUES (1) UNION ALL SELECT o.id FROM orders o;

-- name: vl_arm_intersect :many
-- expect: NN
-- note: a total in the intersection equals 1.5
SELECT o.total FROM orders o INTERSECT VALUES (1.5);

-- name: vl_with :many
-- expect: NN NN
-- note: count's subquery always has its row
WITH c AS (SELECT u.name FROM users u) VALUES ((SELECT count(*) FROM c), 'x');

-- name: vl_nested :many
-- expect: NN NN
VALUES ((VALUES (1)), 2);

-- name: vl_order_by :many
-- expect: NN ⊤
VALUES (1, 'b'), (2, NULL) ORDER BY column2;

-- name: vl_common_type :many
-- expect: ⊤
-- note: PostgreSQL types the column over all rows (int); a UNION would type pairwise and refuse it
VALUES (NULL), (NULL), (1);

-- name: vl_composite :many
-- expect: NN NUL
SELECT (v.c).street, (v.c).city FROM (VALUES (ROW('s', NULL, 'z')::postal)) AS v(c);

-- name: vl_composite_rows :many
-- expect: NN
-- note: zip is NULL in the second row only, where city is 'c'
SELECT (v.c).city FROM (VALUES (ROW('s', NULL, 'z')::postal), (ROW('t', 'c', NULL)::postal)) AS v(c) WHERE (v.c).zip IS NULL;

-- name: vl_params :many
-- expect: ⊤ NN
VALUES (:p1::int, 1);

-- name: vl_in :many
-- expect: NN
-- note: age IN (...) holds only for a value
SELECT u.age FROM users u WHERE u.age IN (VALUES (1), (2));

-- name: vl_join :many
-- expect: NN NN
SELECT a.x, b.y FROM (VALUES (1), (NULL)) AS a(x) JOIN (VALUES (1, 'one')) AS b(x, y) ON a.x = b.x;

-- name: vl_full_join_using :many
-- expect: NN ⊤ ⊤
-- note: a FULL JOIN's merged x is one of two values
SELECT x, a.n, b.m FROM (VALUES (1, 'a')) AS a(x, n) FULL JOIN (VALUES (2, 'b')) AS b(x, m) USING (x);
