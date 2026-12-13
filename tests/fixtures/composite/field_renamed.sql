-- (u).f on a FROM item whose columns an alias column list renames. PostgreSQL reads a field of a
-- FROM item's whole row through the FROM item's names (ParseComplexProjection's whole-row case,
-- scanNSItemForColumn): with FROM users AS u(email, x, id), (u).id is the third column,
-- users.email. An engine reading the field in the whole row's type (users: id, name, email...)
-- would read users.id. The controls: a subquery's whole row is a record named by the FROM
-- item's names, and a WHERE fact on u.email reaches (u).email.
-- users: id NOT NULL, name NOT NULL, email nullable, then manager_id...; active: users' id, email
-- WHERE email IS NOT NULL

-- name: field_renamed_table :many
-- expect: NN
-- note: u(x) renames id: (u).x is users.id; x is no field of the type users
SELECT (u).x FROM users AS u(x);

-- name: field_renamed_table_swapped :many
-- expect: NN ⊤ ⊤
-- note: u(email, x, id) renames id, name, email: (u).email is users.id (never NULL), (u).id is
-- users.email (NULL in some rows), (u).manager_id keeps its name
SELECT (u).email, (u).id, (u).manager_id FROM users AS u(email, x, id);

-- name: field_renamed_view :many
-- expect: NN NN
-- note: the same for a view: v(x) renames id
SELECT (v).x, (v).email FROM active AS v(x);

-- name: field_renamed_subquery_swapped :many
-- expect: NUL NN
-- note: control: s(b, a) swaps the names, (s).b is the first column (NULL), (s).a the second (1)
SELECT (s).b, (s).a FROM (SELECT NULL::int AS a, 1 AS b) s(b, a);

-- name: field_where_fact :many
-- expect: NN
-- note: control: the WHERE says u.email is set, read back as (u).email
SELECT (u).email FROM users u WHERE u.email IS NOT NULL;
