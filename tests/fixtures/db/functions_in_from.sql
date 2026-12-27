-- the functions expressions/functions_in_from.sql reads in FROM
DROP SCHEMA IF EXISTS fn_from CASCADE;
CREATE SCHEMA fn_from;
-- a row type with a dropped attribute: b sits after a hole
CREATE TYPE fn_from.pair AS (a int, gone text, b text);
ALTER TYPE fn_from.pair DROP ATTRIBUTE gone;
-- strict, no set: NULL on a NULL argument, which FROM reads as a row of NULLs
CREATE FUNCTION fn_from.one_pair(x int) RETURNS fn_from.pair STRICT
    LANGUAGE sql AS $$SELECT ROW(x, 'x')::fn_from.pair$$;
-- a set of booleans, read in WHERE
CREATE FUNCTION fn_from.flags() RETURNS SETOF boolean
    LANGUAGE sql AS $$VALUES (true), (false), (NULL)$$;
-- a view over a function in FROM
CREATE VIEW fn_from.v AS SELECT g FROM generate_series(1, 2) AS g;
