-- the operators the introspection fetches, each read in one btree family
-- (test_introspection_comparisons.py): a btree family of the user's over int, its operators
-- named apart (<<<, <<=, ===, >>=, >>>); a second family holding PostgreSQL's own int
-- operators, so that = is in two families; a negator of the user's ===, read as its <>; an
-- operator whose negator is a family's < (not an =), read as no comparison; a type of the
-- user's whose operators are in two families, its default class's created second
DROP SCHEMA IF EXISTS intro_cmp CASCADE;
CREATE SCHEMA intro_cmp;
CREATE OPERATOR intro_cmp.<<< (LEFTARG = int, RIGHTARG = int, FUNCTION = int4lt);
CREATE OPERATOR intro_cmp.<<= (LEFTARG = int, RIGHTARG = int, FUNCTION = int4le);
CREATE OPERATOR intro_cmp.=== (LEFTARG = int, RIGHTARG = int, FUNCTION = int4eq);
CREATE OPERATOR intro_cmp.>>= (LEFTARG = int, RIGHTARG = int, FUNCTION = int4ge);
CREATE OPERATOR intro_cmp.>>> (LEFTARG = int, RIGHTARG = int, FUNCTION = int4gt);
CREATE OPERATOR CLASS intro_cmp.mine_ops FOR TYPE int USING btree AS
    OPERATOR 1 intro_cmp.<<<, OPERATOR 2 intro_cmp.<<=, OPERATOR 3 intro_cmp.===,
    OPERATOR 4 intro_cmp.>>=, OPERATOR 5 intro_cmp.>>>,
    FUNCTION 1 btint4cmp(int, int);
CREATE OPERATOR CLASS intro_cmp.also_ops FOR TYPE int USING btree AS
    OPERATOR 1 <, OPERATOR 2 <=, OPERATOR 3 =, OPERATOR 4 >=, OPERATOR 5 >,
    FUNCTION 1 btint4cmp(int, int);
-- !== in no family, its negator === is mine_ops' =: its <>
CREATE OPERATOR intro_cmp.!== (
    LEFTARG = int, RIGHTARG = int, FUNCTION = int4ne, NEGATOR = OPERATOR(intro_cmp.===)
);
-- ~~~ in no family, its negator <<< is mine_ops' <, not an =: no comparison
CREATE OPERATOR intro_cmp.~~~ (
    LEFTARG = int, RIGHTARG = int, FUNCTION = int4ge, NEGATOR = OPERATOR(intro_cmp.<<<)
);
-- pt's operators are in first_ops (created first: the lower OID) and in second_ops, pt's
-- default class: they are read in first_ops, the one of smallest OID, PostgreSQL's
-- tie-break
CREATE TYPE intro_cmp.pt AS (x int);
CREATE FUNCTION intro_cmp.pt_lt(intro_cmp.pt, intro_cmp.pt) RETURNS bool
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT $1.x < $2.x';
CREATE FUNCTION intro_cmp.pt_le(intro_cmp.pt, intro_cmp.pt) RETURNS bool
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT $1.x <= $2.x';
CREATE FUNCTION intro_cmp.pt_eq(intro_cmp.pt, intro_cmp.pt) RETURNS bool
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT $1.x = $2.x';
CREATE FUNCTION intro_cmp.pt_ge(intro_cmp.pt, intro_cmp.pt) RETURNS bool
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT $1.x >= $2.x';
CREATE FUNCTION intro_cmp.pt_gt(intro_cmp.pt, intro_cmp.pt) RETURNS bool
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT $1.x > $2.x';
CREATE FUNCTION intro_cmp.pt_cmp(intro_cmp.pt, intro_cmp.pt) RETURNS int
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT btint4cmp($1.x, $2.x)';
CREATE OPERATOR intro_cmp.< (
    LEFTARG = intro_cmp.pt, RIGHTARG = intro_cmp.pt, FUNCTION = intro_cmp.pt_lt
);
CREATE OPERATOR intro_cmp.<= (
    LEFTARG = intro_cmp.pt, RIGHTARG = intro_cmp.pt, FUNCTION = intro_cmp.pt_le
);
CREATE OPERATOR intro_cmp.= (
    LEFTARG = intro_cmp.pt, RIGHTARG = intro_cmp.pt, FUNCTION = intro_cmp.pt_eq
);
CREATE OPERATOR intro_cmp.>= (
    LEFTARG = intro_cmp.pt, RIGHTARG = intro_cmp.pt, FUNCTION = intro_cmp.pt_ge
);
CREATE OPERATOR intro_cmp.> (
    LEFTARG = intro_cmp.pt, RIGHTARG = intro_cmp.pt, FUNCTION = intro_cmp.pt_gt
);
CREATE OPERATOR CLASS intro_cmp.first_ops FOR TYPE intro_cmp.pt USING btree AS
    OPERATOR 1 intro_cmp.<, OPERATOR 2 intro_cmp.<=, OPERATOR 3 intro_cmp.=,
    OPERATOR 4 intro_cmp.>=, OPERATOR 5 intro_cmp.>,
    FUNCTION 1 intro_cmp.pt_cmp(intro_cmp.pt, intro_cmp.pt);
CREATE OPERATOR CLASS intro_cmp.second_ops DEFAULT FOR TYPE intro_cmp.pt USING btree AS
    OPERATOR 1 intro_cmp.<, OPERATOR 2 intro_cmp.<=, OPERATOR 3 intro_cmp.=,
    OPERATOR 4 intro_cmp.>=, OPERATOR 5 intro_cmp.>,
    FUNCTION 1 intro_cmp.pt_cmp(intro_cmp.pt, intro_cmp.pt);
