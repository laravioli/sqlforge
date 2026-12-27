-- the functions specific/extension_function_columns.sql reads in FROM: each kind of result
-- whose columns the parser expands (expandRTE), the types the extension writes
DROP SCHEMA IF EXISTS fn_columns CASCADE;
CREATE SCHEMA fn_columns;
-- a row type with a dropped attribute: the function's columns keep its place
CREATE TYPE fn_columns.pair AS (a int, gone text, b text);
ALTER TYPE fn_columns.pair DROP ATTRIBUTE gone;
CREATE FUNCTION fn_columns.pairs() RETURNS SETOF fn_columns.pair
    LANGUAGE sql AS $$SELECT ROW(1, 'x')::fn_columns.pair$$;
CREATE DOMAIN fn_columns.dpair AS fn_columns.pair;
CREATE FUNCTION fn_columns.dpairs() RETURNS SETOF fn_columns.dpair
    LANGUAGE sql AS $$SELECT ROW(1, 'x')::fn_columns.dpair$$;
-- a record of OUT parameters, RETURNS TABLE, a polymorphic OUT parameter
CREATE FUNCTION fn_columns.outs(OUT k int, OUT v boolean) RETURNS SETOF record
    LANGUAGE sql AS $$SELECT 1, true$$;
CREATE FUNCTION fn_columns.tab(n int) RETURNS TABLE (id int, flag boolean)
    LANGUAGE sql AS $$SELECT n, true$$;
CREATE FUNCTION fn_columns.poly(x anyelement, OUT y anyelement, OUT z int)
    LANGUAGE sql AS $$SELECT x, 1$$;
-- a table's row type, and a view over a function
CREATE TABLE fn_columns.t (id int PRIMARY KEY, j jsonb, arr int[]);
CREATE FUNCTION fn_columns.rows_of_t() RETURNS SETOF fn_columns.t
    LANGUAGE sql AS $$SELECT 1, NULL::jsonb, NULL::int[]$$;
CREATE VIEW fn_columns.v AS SELECT g FROM generate_series(1, 2) AS g;
