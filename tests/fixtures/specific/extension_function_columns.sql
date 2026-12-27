-- the statements test_extension_function_columns.py asks the sqlforge_tree extension for
-- (pgext/), on schema fn_columns (db/extension_function_columns.sql): each kind of result a
-- function in FROM can have, whose columns' types the extension writes, and where such a
-- function can be. Each is read under SELECT 1: these statements check the tree's types

-- name: scalar :many
-- expect: NN
SELECT 1 AS one FROM generate_series(1, 2) AS g;

-- name: polymorphic_scalar :many
-- expect: NN
SELECT 1 AS one FROM unnest(ARRAY['a', 'b']) AS u;

-- name: row_type :many
-- expect: NN
SELECT 1 AS one FROM fn_columns.pairs() AS p;

-- name: domain_over_row :many
-- expect: NN
SELECT 1 AS one FROM fn_columns.dpairs() AS d;

-- name: table_rows :many
-- expect: NN
SELECT 1 AS one FROM fn_columns.rows_of_t() AS r;

-- name: out_parameters :many
-- expect: NN
SELECT 1 AS one FROM fn_columns.outs() AS o;

-- name: returns_table :many
-- expect: NN
SELECT 1 AS one FROM fn_columns.tab(1) AS t;

-- name: built_in_out :many
-- expect: NN
SELECT 1 AS one FROM jsonb_each('{"a": 1}') AS e;

-- name: polymorphic_out :many
-- expect: NN
SELECT 1 AS one FROM fn_columns.poly(1.5) AS p;

-- name: column_definition_list :many
-- expect: NN
SELECT 1 AS one FROM jsonb_to_recordset('[{"a": 1}]') AS r (a int, b text);

-- name: rows_from :many
-- expect: NN
SELECT 1 AS one FROM ROWS FROM (generate_series(1, 2), jsonb_each('{"a": 1}')) AS r;

-- name: several_unnest :many
-- expect: NN
SELECT 1 AS one FROM unnest(ARRAY[1], ARRAY['x']) AS u;

-- name: ordinality :many
-- expect: NN
SELECT 1 AS one FROM generate_series(1, 2) WITH ORDINALITY AS g;

-- name: not_a_set :many
-- expect: NN
SELECT 1 AS one FROM lower('A') AS l;

-- name: expression :many
-- expect: NN
SELECT 1 AS one FROM COALESCE(1, 2) AS c;

-- name: constant :many
-- expect: NN
SELECT 1 AS one FROM CAST('1' AS integer) AS x;

-- name: in_sublink :many
-- expect: NN
SELECT 1 AS one WHERE EXISTS (SELECT FROM generate_series(1, 3) AS g);

-- name: in_with_query :many
-- expect: NN
WITH w AS (SELECT g FROM generate_series(1, 2) AS g) SELECT 1 AS one FROM w;

-- name: in_view :many
-- expect: NN
SELECT 1 AS one FROM fn_columns.v;

-- name: in_set_operation :many
-- expect: NN
SELECT 1 AS one FROM (SELECT g FROM generate_series(1, 2) AS g UNION ALL SELECT 3) AS u;

-- a dropped attribute's place: a column reference, p.* and the whole row read around it
-- name: dropped_unread :many
-- expect: NN
WITH s AS (SELECT p.*, p AS whole, p.a AS a2, p.b AS b2 FROM fn_columns.pairs() AS p)
SELECT 1 AS one FROM s;
