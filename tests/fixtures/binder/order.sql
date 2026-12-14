-- name resolution order, two rules binder/rules.sql doesn't cover. Each reads a NULL through the
-- name PostgreSQL picks; an engine picking the other candidate (never NULL) would claim NOT
-- NULL, which the soundness test sees on the data.
-- search_path: public

-- name: outer_column_before_inner_row :many
-- expect: NUL
-- note: u is the outer column o.u (NULL): a column name of any level comes before the whole row of the alias u
-- note: in x, u is no column of the item u (its column is ?column?): it is the column u of the
-- level above (o.u, NULL), not the whole row of the item u (never NULL): a column at any level
-- comes before a whole row (colNameToVar, then refnameNamespaceItem)
SELECT x.v FROM (SELECT NULL::int AS u) AS o, LATERAL (SELECT u AS v FROM (SELECT 1) AS u) AS x;

-- name: not_lateral_skips_beside :many
-- expect: NUL
-- note: s is not LATERAL: w.k is the outer w's k (NULL), not its sibling's
-- note: s has no LATERAL: it can't see the w beside it (3), and reads the w of the level above
-- (NULL), visible to x's LATERAL
SELECT x.v FROM (SELECT NULL::int AS k) AS w, LATERAL (SELECT s.v FROM (SELECT 3 AS k) AS w, (SELECT w.k AS v) AS s) AS x;
