-- schema srf_ops, for expressions/set_returning_calls.sql: a user's operator whose function
-- returns a set, which the executor runs as a set-returning call, side by side with the select
-- list's other ones (IS_SRF_CALL). PostgreSQL ships none
DROP SCHEMA IF EXISTS srf_ops CASCADE;
CREATE SCHEMA srf_ops;
-- strict: a NULL operand gives an empty set; its rows, a to b, are never NULL
CREATE FUNCTION srf_ops.upto(a int, b int) RETURNS SETOF int LANGUAGE sql IMMUTABLE STRICT
    AS $$ SELECT generate_series(a, b) $$;
CREATE OPERATOR srf_ops.### (LEFTARG = int, RIGHTARG = int, FUNCTION = srf_ops.upto);
