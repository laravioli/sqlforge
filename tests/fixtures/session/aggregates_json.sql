-- JSON_ARRAYAGG and JSON_OBJECTAGG (PostgreSQL 16+) are aggregates written as nodes of their own
-- in PostgreSQL's raw tree (JsonArrayAgg, JsonObjectAgg), not FuncCalls. Outside a window, one
-- makes the query an aggregate one: one row even without input rows, where an engine taking
-- the query for a plain one would answer ⊥ ("no row"). In these cases users.id is the primary
-- key, so `u.id IS NULL` leaves no input row.

-- name: aj_arrayagg_no_input :many
-- expect: NUL
-- note: one row, NULL; the engine has no rule for the aggregate's value (before the fix: ⊥)
SELECT json_arrayagg(u.id) FROM users u WHERE u.id IS NULL;

-- name: aj_objectagg_no_input :many
-- expect: NUL
-- note: as aj_arrayagg_no_input
SELECT json_objectagg('k' VALUE u.id) FROM users u WHERE u.id IS NULL;

-- name: aj_constant_beside :many
-- expect: NN NUL
-- note: the row exists, so its constant is set (before the fix: ⊥ ⊥)
SELECT 1 AS one, json_arrayagg(u.id) AS ids FROM users u WHERE u.id IS NULL;

-- name: aj_in_order_by :many
-- expect: NN
-- note: an aggregate in ORDER BY makes the query an aggregate one (before the fix: ⊥)
SELECT 1 AS one FROM users u WHERE u.id IS NULL ORDER BY json_arrayagg(u.id RETURNING jsonb);

-- name: aj_some_input :many
-- expect: ⊤
SELECT json_arrayagg(u.id) FROM users u;

-- name: aj_arrayagg_window_keeps_rows :many
-- expect: ⊥
-- note: a window call (OVER) keeps the rows: none here
SELECT json_arrayagg(u.id) OVER () FROM users u WHERE u.id IS NULL;

-- name: aj_objectagg_window_keeps_rows :many
-- expect: ⊥
-- note: as aj_arrayagg_window_keeps_rows
SELECT json_objectagg('k' VALUE u.id) OVER () FROM users u WHERE u.id IS NULL;

-- name: aj_in_subquery_only :many
-- expect: ⊥
-- note: the aggregate belongs to the subquery: the outer query stays a plain one, with no row
SELECT (SELECT json_arrayagg(o.id) FROM orders o) FROM users u WHERE u.id IS NULL;

-- name: aj_scalar_subquery_no_input :many
-- expect: NN NUL
-- note: the subquery always returns its one row, NULL. Before the fix the engine took it for no row, which a scalar subquery also reads as NULL: NUL, right for a wrong reason
SELECT u.id, (SELECT json_arrayagg(o.id) FROM orders o WHERE o.user_id = u.id AND o.id IS NULL) FROM users u;
