-- schema.table.* outside a select list: the row of a table written without alias, named by its
-- schema, as (row).* (PostgreSQL's transformColumnRef, three names ending in *). A cast reads it
-- as the whole row (t.*::t, as pg_get_viewdef writes a whole row); a call doesn't read its
-- arguments.

-- name: qse_cast :many
-- expect: NN NN
SELECT users.id, public.users.*::users FROM users;

-- name: qse_cast_padded :many
-- expect: NN ⊤
SELECT o.id, public.users.*::users FROM orders o LEFT JOIN users ON users.id = o.buyer_id;

-- name: qse_cast_outer :many
-- expect: NN
SELECT s.r FROM users, LATERAL (SELECT public.users.*::users AS r) AS s;

-- name: qse_call :many
-- expect: NN NN
-- note: row_to_json of a row is never NULL; the engine knows no function (a call is maybe NULL), but the statement is no longer refused: users.id gets its claim
SELECT users.id, row_to_json(public.users.*) FROM users;
