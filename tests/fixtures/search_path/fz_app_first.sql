-- the same name in several schemas: PostgreSQL reads the first along search_path (B9: the engine
-- must read the same table)
-- search_path: fz, app, public

-- name: orders_total :many
-- expect: NN
SELECT o.total FROM orders o;

-- name: users_email :many
-- expect: NN
SELECT u.email FROM users u;

-- name: public_users_email :many
-- expect: ⊤
SELECT u.email FROM public.users u;

-- name: cte_hides_table :many
-- expect: NUL
WITH users AS (SELECT NULL::text AS email) SELECT u.email FROM users u;
