-- schema lax_btree, for expressions/operators.sql: a btree family of the user's over int
-- whose < isn't strict and is true on a NULL. A btree comparison is strict by its function,
-- not by its family: the executor calls this one on a NULL side
DROP SCHEMA IF EXISTS lax_btree CASCADE;
CREATE SCHEMA lax_btree;
CREATE FUNCTION lax_btree.lt(a int, b int) RETURNS boolean
    LANGUAGE sql IMMUTABLE AS 'SELECT coalesce(a < b, true)';
CREATE OPERATOR lax_btree.<# (LEFTARG = int, RIGHTARG = int, FUNCTION = lax_btree.lt);
CREATE OPERATOR lax_btree.<=# (LEFTARG = int, RIGHTARG = int, FUNCTION = int4le);
CREATE OPERATOR lax_btree.=# (LEFTARG = int, RIGHTARG = int, FUNCTION = int4eq);
CREATE OPERATOR lax_btree.>=# (LEFTARG = int, RIGHTARG = int, FUNCTION = int4ge);
CREATE OPERATOR lax_btree.># (LEFTARG = int, RIGHTARG = int, FUNCTION = int4gt);
CREATE OPERATOR CLASS lax_btree.lax_ops FOR TYPE int USING btree AS
    OPERATOR 1 lax_btree.<#, OPERATOR 2 lax_btree.<=#, OPERATOR 3 lax_btree.=#,
    OPERATOR 4 lax_btree.>=#, OPERATOR 5 lax_btree.>#,
    FUNCTION 1 btint4cmp(int, int);
