-- System columns: ctid, xmin, cmin, xmax, cmax and tableoid on a table (a partitioned one too),
-- never NULL but in a row an outer join padded. Checked on PostgreSQL 18: a view has none, a
-- matview has them (sqlforge reads a matview as a view: refused, sound), `(u).ctid` and
-- `u.ctid` under an alias column list are accepted, a system column next to a column of the
-- same name is ambiguous.

-- name: sc_all :many
-- expect: NN NN NN NN NN NN
SELECT ctid, xmin, cmin, xmax, cmax, tableoid FROM users;

-- name: sc_qualified :many
-- expect: NN NN
SELECT u.ctid, u.tableoid FROM users u;

-- name: sc_schema_qualified :many
-- expect: NN
SELECT public.users.xmin FROM users;

-- name: sc_alias_column_list :many
-- expect: NN NN
-- note: u(a) renames id, not ctid
SELECT u.ctid, u.a FROM users AS u(a);

-- name: sc_named :many
-- expect: NN NN
-- note: PostgreSQL names both after the column: xmin, ctid
SELECT u.xmin::text, ctid FROM users u;

-- name: sc_padded :many
-- expect: NN ⊤ ⊤
SELECT u.id, o.ctid, o.tableoid FROM users u LEFT JOIN orders o ON o.user_id = u.id;

-- name: sc_padded_left :many
-- expect: NN ⊤
SELECT o.id, u.xmax FROM users u RIGHT JOIN orders o ON o.user_id = u.id;

-- name: sc_matched :many
-- expect: NN
-- note: the WHERE keeps the matched rows only
SELECT o.xmin FROM users u LEFT JOIN orders o ON o.user_id = u.id WHERE o.id IS NOT NULL;

-- name: sc_whole_row_field :many
-- expect: NN
SELECT (u).ctid FROM users u;

-- name: sc_outer :many
-- expect: NN
-- note: no table at the subquery's level: the outer users' ctid. The engine takes a scalar subquery as maybe empty, even one that always has its row: (SELECT u.id) FROM users u is ⊤ too (findings B.13)
SELECT (SELECT ctid FROM (SELECT 1 AS x) s) FROM users;

-- name: sc_correlated_where :many
-- expect: ⊥
-- note: o.tableoid is public.orders' oid and u.tableoid public.users': never equal, so EXISTS never holds (corrected 2026-12-17, was NN)
SELECT u.id FROM users u WHERE EXISTS (SELECT 1 FROM orders o WHERE o.tableoid = u.tableoid);

-- name: sc_derived_column :many
-- expect: NN
-- note: s.ctid is the subquery's own column, named ctid
SELECT s.ctid FROM (SELECT u.ctid FROM users u) s;

-- name: sc_with :many
-- expect: NN NN
WITH c AS (SELECT u.ctid AS c, u.id FROM users u) SELECT c.c, c.id FROM c;

-- name: sc_partitioned :many
-- expect: NN NN
-- note: each row's own partition
SELECT tableoid, ctid FROM fz.pa;

-- name: sc_tablesample :many
-- expect: NN
SELECT ctid FROM users TABLESAMPLE SYSTEM (100);
