-- a subquery the engine can't analyse (a function in its FROM) is a row of maybe NULL
-- columns, maybe none: the rest of the statement is still read

-- name: scalar_subquery_over_function :many
-- expect: NN ⊤
-- note: generate_series(1, c) has no row when c < 1: the subquery is NULL then
SELECT t.id, (SELECT g FROM generate_series(1, t.c) g LIMIT 1) AS first FROM pz.t t;

-- name: in_subquery_over_function :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a IN (SELECT g FROM generate_series(1, 3) g);
