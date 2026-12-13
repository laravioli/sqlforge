-- (u.*).f: PostgreSQL reads it as the column u.f ("(foo.*).bar", ParseComplexProjection).
-- users: id NN, name NN, email ⊤, addr ⊤ (public.postal: street, city, zip).

-- name: sf_columns :many
-- expect: ⊤ NN
SELECT (u.*).email, (u.*).name FROM users u;

-- name: sf_schema_qualified :many
-- expect: NN
SELECT (public.users.*).name FROM users;

-- name: sf_padded :many
-- expect: NN ⊤
SELECT o.id, (u.*).name FROM orders o LEFT JOIN users u ON u.id = o.buyer_id;

-- name: sf_steps_after :many
-- expect: ⊤
-- note: (u.*).addr is u.addr, then its field city
SELECT (u.*).addr.city FROM users u;

-- name: sf_outer :many
-- expect: NN
SELECT o.id FROM orders o WHERE EXISTS (SELECT 1 FROM users u WHERE u.id = (o.*).user_id);

-- name: sf_alias_column_list :many
-- expect: NN
-- note: u(a) renames id to a
SELECT (u.*).a FROM users AS u(a);

-- name: sf_where :many
-- expect: NN
SELECT (u.*).email FROM users u WHERE (u.*).email IS NOT NULL;
