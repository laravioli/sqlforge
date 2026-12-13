-- A join with an alias, as PostgreSQL builds it (transformFromClauseItem, parse_clause.c): every
-- join has its own range table entry holding all its columns (USING / NATURAL merged columns
-- first, then each side's others); (a JOIN b ...) AS j(x) names it j, renames its first columns
-- and hides a and b; JOIN b USING (k) AS u names only the merged columns, a and b staying visible
-- (u.* is k, u is ROW(k): transformWholeRowRef).
-- fz.acct: id NN, name NN, email ⊤, score ⊤. fz.orders: id NN, acct_id ⊤, total NN, note ⊤.
-- fz.tag: id ⊤, label ⊤.
-- search_path: fz, public

-- name: ja_star :many
-- expect: NN NN ⊤ ⊤ NN NN NN ⊤
-- note: acct's columns then orders'; the ON keeps acct_id
SELECT j.* FROM (fz.acct a JOIN fz.orders o ON o.acct_id = a.id) AS j;

-- name: ja_columns :many
-- expect: NN ⊤
SELECT j.name, j.note FROM (fz.acct a JOIN fz.orders o ON o.acct_id = a.id) AS j;

-- name: ja_alias_list :many
-- expect: NN NN
-- note: aid renames acct's id, the first column
SELECT j.aid, j.name FROM (fz.acct a JOIN fz.orders o ON o.acct_id = a.id) AS j(aid);

-- name: ja_unqualified :many
-- expect: NN NN
SELECT name, total FROM (fz.acct a JOIN fz.orders o ON o.acct_id = a.id) AS j;

-- name: ja_left :many
-- expect: NN ⊤
SELECT j.name, j.total FROM (fz.acct a LEFT JOIN fz.orders o ON o.acct_id = a.id) AS j;

-- name: ja_right_where :many
-- expect: NN
-- note: an email means acct's side was matched
SELECT j.name FROM (fz.acct a RIGHT JOIN fz.orders o ON o.acct_id = a.id) AS j WHERE j.email IS NOT NULL;

-- name: ja_using :many
-- expect: NN NN ⊤ ⊤ ⊤ NN ⊤
-- note: id merged once, first
SELECT * FROM (fz.acct a JOIN fz.orders o USING (id)) AS j;

-- name: ja_using_alias_list :many
-- expect: NN NN
-- note: k renames the merged id
SELECT j.k, j.total FROM (fz.acct a JOIN fz.orders o USING (id)) AS j(k);

-- name: ja_full_using :many
-- expect: NN ⊤ ⊤
-- note: the merged id is one side's or the other's
SELECT j.id, j.name, j.total FROM (fz.acct a FULL JOIN fz.orders o USING (id)) AS j;

-- name: ja_natural :many
-- expect: NN NN ⊤ ⊤ ⊤
SELECT * FROM (fz.acct a NATURAL JOIN fz.tag t) AS j;

-- name: ja_using_alias :many
-- expect: NN NN NN
-- note: a and o stay visible beside u
SELECT u.id, a.name, o.total FROM fz.acct a JOIN fz.orders o USING (id) AS u;

-- name: ja_using_alias_star :many
-- expect: NN ⊤ ⊤
-- note: u.* is the merged id only
SELECT u.*, a.id, o.id FROM fz.acct a FULL JOIN fz.orders o USING (id) AS u;

-- name: ja_using_alias_row :many
-- expect: NN
-- note: u is ROW(id), never NULL
SELECT u::text AS r FROM fz.acct a LEFT JOIN fz.orders o USING (id) AS u;

-- name: ja_both_aliases :many
-- expect: NN ⊤
-- note: the outer alias j hides u as well
SELECT j.id, j.note FROM (fz.acct a JOIN fz.orders o USING (id) AS u) AS j;

-- name: ja_outer_visible :many
-- expect: NN
-- note: inside, a is hidden by j: a.name is the outer query's a
SELECT a.id FROM fz.acct a WHERE EXISTS (SELECT 1 FROM (fz.acct a JOIN fz.orders o USING (id)) AS j WHERE a.name = j.name);

-- name: ja_nested :many
-- expect: NN ⊤
SELECT j.name, c.label FROM (fz.acct a JOIN fz.orders o ON o.acct_id = a.id) AS j JOIN fz.tag c ON c.id = j.total;

-- name: ja_lateral :many
-- expect: ⊤
SELECT s.v FROM (fz.acct a JOIN fz.orders o ON o.acct_id = a.id) AS j, LATERAL (SELECT j.email AS v) s;

-- name: ja_whole_row :many
-- expect: NN NN
SELECT j IS NULL AS n, j::text AS r FROM (fz.acct a LEFT JOIN fz.orders o ON false) AS j;

-- name: ja_padded :many
-- expect: NN ⊤
SELECT o2.id, j.name FROM fz.orders o2 LEFT JOIN (fz.acct a JOIN fz.orders o ON o.acct_id = a.id) AS j ON j.acct_id = o2.acct_id;

-- name: ja_where :many
-- expect: NN
SELECT j.note FROM (fz.acct a JOIN fz.orders o ON o.acct_id = a.id) AS j WHERE j.note IS NOT NULL;

-- name: ja_field_star :many
-- expect: NN NN ⊤ ⊤ ⊤ ⊤
-- note: (s.r).* of a join's whole row through a subquery: a record named as j names its
-- columns, i, n, email, score, id, label
SELECT (s.r).* FROM (SELECT j AS r FROM (fz.acct a CROSS JOIN fz.tag t) AS j(i, n)) s;
