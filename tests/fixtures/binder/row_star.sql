-- u.* and (c).* inside ROW() and VALUES expand into their columns, as in a select list
-- (transformExpressionList, parse_target.c, used by transformRowExpr and transformValuesClause):
-- ROW(u.*) is a row of u's columns, not a row of one field holding u.
-- fz.acct: id NN, name NN, email ⊤, score ⊤. fz.orders: id NN, acct_id ⊤, total NN, note ⊤.
-- fz.nest: id NN, a fz.audit, p fz.pair NOT NULL; fz.pair (x int, y text).
-- search_path: fz, public

-- name: rs_row_cast :many
-- expect: NN
SELECT ROW(a.*)::fz.acct AS r FROM fz.acct a;

-- name: rs_row_cast_fields :many
-- expect: NN ⊤
-- note: the cast reads the row's fields one by one
SELECT (ROW(a.*)::fz.acct).name, (ROW(a.*)::fz.acct).email FROM fz.acct a;

-- name: rs_row_is_null :many
-- expect: ⊥
-- note: id and name are NOT NULL: ROW(a.*) is never all NULL
SELECT a.id FROM fz.acct a WHERE ROW(a.*) IS NULL;

-- name: rs_row_padded_is_null :many
-- expect: NN NUL
-- note: only a padded a has all its columns NULL
SELECT o.id, a.id FROM fz.orders o LEFT JOIN fz.acct a ON a.id = o.acct_id WHERE ROW(a.*) IS NULL;

-- name: rs_row_nested_cast :many
-- expect: NN
-- note: p is NOT NULL, kept through the cast to nest's own type
SELECT (ROW(n.*)::fz.nest).p FROM fz.nest n;

-- name: rs_row_field_star :many
-- expect: NN
-- note: ROW((n.p).*) IS NOT NULL holds when both fields of p are set
SELECT (n.p).x FROM fz.nest n WHERE ROW((n.p).*) IS NOT NULL;

-- name: rs_row_compare :many
-- expect: ⊤
-- note: four fields on each side
SELECT ROW(a.*) = ROW(a.id, a.name, a.email, a.score) AS same FROM fz.acct a;

-- name: rs_row_appended :many
-- expect: NN NN
-- note: f5 is the 1 after a's four columns
SELECT (ROW(a.*, 1)).f5 IS NULL AS n, ROW(a.*, a.email) IS NULL AS m FROM fz.acct a;

-- name: rs_values_star :many
-- expect: NN NN ⊤ ⊤
SELECT v.* FROM fz.acct a, LATERAL (VALUES (a.*)) v;

-- name: rs_values_field_star :many
-- expect: ⊤ ⊤
SELECT v.* FROM fz.nest n, LATERAL (VALUES ((n.p).*)) v;

-- name: rs_values_star_rows :many
-- expect: NN ⊤
-- note: the second row has no name
SELECT v.column1, v.column2 FROM fz.acct a, LATERAL (VALUES (a.*), (0, NULL, NULL, NULL)) v;

-- name: rs_outer_row :many
-- expect: NN
SELECT s.r FROM fz.acct a, LATERAL (SELECT ROW(a.*)::fz.acct AS r) s;

-- name: rs_row_qualified :many
-- expect: NN
SELECT (ROW(public.users.*)::users).name FROM users;
