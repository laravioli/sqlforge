-- the same name in several schemas: PostgreSQL reads the first along search_path (here the default)

-- name: orders_total :many
-- expect: ⊤
SELECT o.total FROM orders o;

-- name: users_email :many
-- expect: ⊤
SELECT u.email FROM users u;

-- name: users_email_qualified :many
-- expect: NN
SELECT u.email FROM app.users u;
