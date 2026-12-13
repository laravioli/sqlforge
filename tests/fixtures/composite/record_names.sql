-- A FROM item's whole row read by field name once it went through a column. Checked on
-- PostgreSQL 16 and 18:
-- - a table's or view's whole row is of its row type, whatever an alias column list renames
--   (FROM users AS u(x): (r).x is refused, "column x not found in data type users");
-- - a subquery's or WITH query's is a record named by the FROM item's names, the alias column list
--   applied ((SELECT 1 AS a) s(z): (r).a is refused, "could not identify column a in record").
-- The swapped cases read the right column only with the right names: the other names would cross
-- a NULL column with a never-NULL one (unsound).
-- users: id NOT NULL, name NOT NULL, email nullable; active: users' id, email WHERE email IS NOT NULL

-- name: record_names_table_alias_list :many
-- expect: NN ⊤
-- note: u(x) renames id for this query only; the whole row stays of type users
SELECT (q.r).id, (q.r).email FROM (SELECT u AS r FROM users AS u(x)) q;

-- name: record_names_table_swapped :many
-- expect: NN ⊤
-- note: u(email, x, id) renames id, name, email; the whole row's fields keep users' names, so
-- (q.r).email is the real email (nullable), not the first column
SELECT (q.r).id, (q.r).email FROM (SELECT u AS r FROM users AS u(email, x, id)) q;

-- name: record_names_view_alias_list :many
-- expect: NN NN
-- note: the same for a view: the whole row is of type active
SELECT (q.r).id, (q.r).email FROM (SELECT v AS r FROM active AS v(x)) q;

-- name: record_names_subquery_alias_list :many
-- expect: NN NN
-- note: s(z) renames a: the record is (z, b)
SELECT (q.r).z, (q.r).b FROM (SELECT s AS r FROM (SELECT 1 AS a, 2 AS b) s(z)) q;

-- name: record_names_subquery_swapped :many
-- expect: NUL NN
-- note: s(b, a) swaps the names: b is the first column (NULL), a the second (1); the subquery's own
-- names would read them crossed
SELECT (q.r).b, (q.r).a FROM (SELECT s AS r FROM (SELECT NULL::int AS a, 1 AS b) s(b, a)) q;

-- name: record_names_with_column_list :many
-- expect: NN
-- note: WITH c(x) renames a: the record is (x)
WITH c(x) AS (SELECT 1 AS a) SELECT (q.r).x FROM (SELECT c AS r FROM c) q;

-- name: record_names_with_swapped :many
-- expect: NUL NN
-- note: WITH c(b, a) swaps the names, as s(b, a) above
WITH c(b, a) AS (SELECT NULL::int AS a, 1 AS b) SELECT (q.r).b, (q.r).a FROM (SELECT c AS r FROM c) q;

-- name: record_names_with_alias_list :many
-- expect: NN
-- note: FROM c AS d(y) renames a for this reading: the record is (y)
WITH c AS (SELECT 1 AS a) SELECT (q.r).y FROM (SELECT d AS r FROM c AS d(y)) q;

-- name: record_names_set_operation :many
-- expect: ⊤
-- note: a set operation's names are its left side's; the right side's NULL reaches a
SELECT (q.r).a FROM (SELECT s AS r FROM (SELECT 1 AS a UNION SELECT NULL) s) q;

-- name: record_names_padded :many
-- expect: NUL
-- note: s is padded by the LEFT JOIN: its whole row is NULL, its field too
SELECT (q.r).a FROM (SELECT s AS r FROM (SELECT 1) o LEFT JOIN (SELECT 1 AS a) s ON false) q;
