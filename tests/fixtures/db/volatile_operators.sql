-- schema volatile_ops, for expressions/volatile_operators.sql: a user's operators on volatile
-- functions. Of four calls in a row, whichever operator makes them, three answer true (1) and
-- one false (0): two reads of one expression may differ
DROP SCHEMA IF EXISTS volatile_ops CASCADE;
CREATE SCHEMA volatile_ops;
CREATE SEQUENCE volatile_ops.calls;
CREATE FUNCTION volatile_ops.flip(a int, b int) RETURNS boolean LANGUAGE sql VOLATILE STRICT
    AS $$ SELECT nextval('volatile_ops.calls') % 4 <> 0 $$;
CREATE OPERATOR volatile_ops.<~> (LEFTARG = int, RIGHTARG = int, FUNCTION = volatile_ops.flip);
CREATE FUNCTION volatile_ops.count(a int, b int) RETURNS int LANGUAGE sql VOLATILE STRICT
    AS $$ SELECT (nextval('volatile_ops.calls') % 4 <> 0)::int $$;
CREATE OPERATOR volatile_ops.<+> (LEFTARG = int, RIGHTARG = int, FUNCTION = volatile_ops.count);
