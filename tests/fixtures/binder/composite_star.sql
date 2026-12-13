-- (c).*, a composite's fields as columns, in a FROM subquery: PostgreSQL gives one column per
-- field. At the top level an engine counting (s.r).* as one column sees the count differ from
-- PostgreSQL's and refuses the statement (all maybe NULL); inside a subquery, an outer query
-- reads it.
-- fz.t: id int NOT NULL, x int, p fz.person, a fz.addr NOT NULL, arr int[]
-- search_path: fz, public

-- name: composite_star_read_by_name :many
-- expect: ⊤
-- note: q.x is the field x of t (nullable); the binder names the item (s.x).* x and reads it
SELECT q.x FROM (SELECT (s.x).* FROM (SELECT t AS x FROM fz.t) s) q;

-- name: composite_star_then_column :many
-- expect: NN ⊤ ⊤ NN ⊤ NN
-- note: one is the 6th column for PostgreSQL, the 2nd for the binder
SELECT q.* FROM (SELECT (s.r).*, 1 AS one FROM (SELECT t AS r FROM fz.t) s) q;

-- name: composite_star_of_a_row :many
-- expect: NN ⊤ ⊤ NN ⊤
-- note: (t).* at the top level, t a whole row
SELECT (t).* FROM fz.t;
