-- t.* outside a select list, ROW() and VALUES is t's whole row, as t (transformColumnRef's
-- "A.* ... means whole-row value", transformWholeRowRef in parse_expr.c): a cast, IS NULL, a
-- comparison, COALESCE, an array, (t.*).*.
-- fz.acct: id NN, name NN, email ⊤, score ⊤. fz.orders: id NN, acct_id ⊤, total NN, note ⊤.
-- search_path: fz, public

-- name: wr_cast_field :many
-- expect: NN ⊤
SELECT (a.*::fz.acct).name, (a.*::fz.acct).email FROM fz.acct a;

-- name: wr_is_null :many
-- expect: ⊥
-- note: a row IS NULL when all its columns are, and id is NOT NULL
SELECT a.id FROM fz.acct a WHERE a.* IS NULL;

-- name: wr_padded_is_null :many
-- expect: NN NUL
SELECT o.id, a.id FROM fz.orders o LEFT JOIN fz.acct a ON a.id = o.acct_id WHERE a.* IS NULL;

-- name: wr_is_not_null :many
-- expect: NN NN
-- note: a row IS NOT NULL when none of its columns is NULL
SELECT a.email, a.score FROM fz.acct a WHERE a.* IS NOT NULL;

-- name: wr_padded_is_not_null :many
-- expect: NN
SELECT a.name FROM fz.orders o LEFT JOIN fz.acct a ON a.id = o.acct_id WHERE a.* IS NOT NULL;

-- name: wr_coalesce :many
-- expect: NN
-- note: a is never NULL, so COALESCE gives a
SELECT (COALESCE(a.*, NULL)).name FROM fz.acct a;

-- name: wr_compare_row :many
-- expect: ⊤
-- note: a ROW() against a composite value compares NULL fields as equal (9.24.6): email may be NULL
SELECT a.email FROM fz.acct a WHERE ROW(a.id, a.name, a.email, a.score) = a.*;

-- name: wr_array :many
-- expect: NN
SELECT ARRAY[a.*] AS arr FROM fz.acct a;

-- name: wr_lateral :many
-- expect: NN
SELECT s.n FROM fz.acct a, LATERAL (SELECT a.* IS NULL AS n) s;

-- name: wr_star_star :many
-- expect: NN NN ⊤ ⊤
-- note: (a.*).* is a.*
SELECT (a.*).* FROM fz.acct a;

-- name: wr_padded_cast :many
-- expect: NN ⊤
SELECT o.id, a.*::fz.acct AS r FROM fz.orders o LEFT JOIN fz.acct a ON a.id = o.acct_id;

-- name: wr_qualified :many
-- expect: ⊥
SELECT users.id FROM users WHERE public.users.* IS NULL;
