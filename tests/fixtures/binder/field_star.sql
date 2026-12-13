-- (c).* in a select list, as PostgreSQL expands it (ExpandIndirectionStar, ExpandRowReference,
-- expandRecordVariable in parse_target.c): a FROM item's whole row gives its columns (as u.*);
-- any other composite one column (c).f per field f of its type, named f: a stored column, a
-- field of one, a cast, a subquery's column that is one of these or a whole row.
-- fz.acct: id NN, name NN, email ⊤, score ⊤. fz.audit: id NN, r fz.acct, rs fz.acct[].
-- fz.nest: id NN, a fz.audit, p fz.pair NOT NULL; fz.pair (x int, y text).
-- fz.t: id NN, x ⊤, p fz.person, a fz.addr NOT NULL, arr ⊤; fz.person (name text, home fz.addr,
-- tags text[]); fz.addr (street text, zip int).
-- search_path: fz, public

-- name: fs_stored :many
-- expect: ⊤ ⊤
-- note: a is NOT NULL, its fields aren't
SELECT (t.a).* FROM fz.t;

-- name: fs_stored_nullable :many
-- expect: ⊤ ⊤ ⊤
SELECT (t.p).* FROM fz.t;

-- name: fs_field_of_field :many
-- expect: ⊤ ⊤
SELECT ((t.p).home).* FROM fz.t;

-- name: fs_field_spelling :many
-- expect: ⊤ ⊤
-- note: (t.p).home.* is ((t.p).home).*
SELECT (t.p).home.* FROM fz.t;

-- name: fs_table_type_column :many
-- expect: ⊤ ⊤ ⊤ ⊤
-- note: a column of a table's row type: its fields may be NULL, whatever the table's NOT NULL
SELECT (a.r).* FROM fz.audit a;

-- name: fs_where_field :many
-- expect: ⊤ NN ⊤ ⊤
SELECT (a.r).* FROM fz.audit a WHERE (a.r).name IS NOT NULL;

-- name: fs_not_null_column :many
-- expect: ⊤ ⊤
SELECT (n.p).* FROM fz.nest n;

-- name: fs_whole_row :many
-- expect: NN NN ⊤ ⊤
-- note: (u).* is u.*
SELECT (u).* FROM fz.acct u;

-- name: fs_whole_row_alias :many
-- expect: NN NN ⊤ ⊤
-- note: named k, name, email, score: the item's names (ExpandSingleTable)
SELECT (x).* FROM fz.acct AS x(k);

-- name: fs_subquery_row :many
-- expect: NN NN ⊤ ⊤
-- note: a table's row through a subquery keeps the table's NOT NULL
SELECT (s.r).* FROM (SELECT a AS r FROM fz.acct a) s;

-- name: fs_subquery_row_alias :many
-- expect: NN NN ⊤ ⊤
-- note: named id, name, email, score: the row's type is fz.acct, whatever x's alias names
SELECT (s.r).* FROM (SELECT x AS r FROM fz.acct AS x(k)) s;

-- name: fs_subquery_record :many
-- expect: NN NN
-- note: a subquery's whole row is a record named as the subquery names its columns
SELECT (s.r).* FROM (SELECT q AS r FROM (SELECT 1 AS a, 'z' AS b) q) s;

-- name: fs_subquery_record_renamed :many
-- expect: NN NUL
-- note: named m, b
SELECT (s.r).* FROM (SELECT q AS r FROM (SELECT 1 AS a, NULL::text AS b) AS q(m)) s;

-- name: fs_subquery_column :many
-- expect: ⊤ ⊤
SELECT (s.c).* FROM (SELECT t.a AS c FROM fz.t) s;

-- name: fs_subquery_field :many
-- expect: ⊤ ⊤
SELECT (s.c).* FROM (SELECT (t.p).home AS c FROM fz.t) s;

-- name: fs_subquery_cast :many
-- expect: NN NUL
SELECT (s.c).* FROM (SELECT ROW(1, NULL)::fz.pair AS c) s;

-- name: fs_cast_row :many
-- expect: NN NUL
SELECT (ROW(1, NULL)::fz.pair).*;

-- name: fs_cast_column :many
-- expect: ⊤ ⊤
SELECT (CAST(n.p AS fz.pair)).* FROM fz.nest n;

-- name: fs_cast_literal :many
-- expect: NN NN
-- note: the engine doesn't read a composite literal's fields
SELECT ('(1,x)'::fz.pair).*;

-- name: fs_cast_unqualified :many
-- expect: NN NN
-- note: pair found through the search path
SELECT (CAST(ROW(2, 'y') AS pair)).*;

-- name: fs_cast_domain :many
-- expect: NN NN NUL NUL
-- note: a domain over a composite has its fields
SELECT (CAST(ROW(1, 'n', NULL, NULL) AS fz.dacct)).*;

-- name: fs_with :many
-- expect: ⊤ ⊤
WITH c AS (SELECT n.p FROM fz.nest n) SELECT (c.p).* FROM c;

-- name: fs_set_operation :many
-- expect: ⊤ ⊤
-- note: the column's type is read on the left arm
SELECT (s.p).* FROM (SELECT n.p FROM fz.nest n UNION ALL SELECT NULL) s;

-- name: fs_repeated :many
-- expect: ⊤ ⊤ NN ⊤ ⊤
SELECT (n.p).*, n.id, (n.p).* FROM fz.nest n;

-- name: fs_read_outside :many
-- expect: NN ⊤
-- note: an outer query reads the expanded columns by name
SELECT q.name, q.email FROM (SELECT (a.r).* FROM fz.audit a WHERE (a.r).name IS NOT NULL) q;

-- name: fs_lateral_outer :many
-- expect: ⊤ ⊤
-- note: refused (all maybe NULL): the subquery's column reads an outer one, and the resolver
-- follows a subquery's columns at its own level only
SELECT (s.c).* FROM fz.nest n, LATERAL (SELECT n.p AS c) s;
