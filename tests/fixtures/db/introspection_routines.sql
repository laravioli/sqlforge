-- the routines the introspection fetches (test_introspection_routines.py): a user's
-- functions, strict or not, of each volatility (VOLATILE when none is written); a procedure,
-- which no query calls; aggregates with and without an initial state, over a strict and a
-- non-strict transition function, one with a final function; a type whose comparisons are
-- in two btree families, each with a comparison support function of its own, one of them
-- not strict
DROP SCHEMA IF EXISTS intro_fn CASCADE;
CREATE SCHEMA intro_fn;
CREATE FUNCTION intro_fn.strict_immutable(a int) RETURNS int
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT a + 1';
CREATE FUNCTION intro_fn.lax_stable(a int) RETURNS int
    LANGUAGE sql STABLE CALLED ON NULL INPUT AS 'SELECT a';
CREATE FUNCTION intro_fn.unsaid(a int) RETURNS int LANGUAGE sql AS 'SELECT a';
CREATE PROCEDURE intro_fn.proc(a int) LANGUAGE sql AS 'SELECT a';
-- the aggregates: over int4pl from 0 (count's shape: an initial state), over int4larger
-- from none (max's shape), over a step that takes NULLs, and one with a final function
CREATE FUNCTION intro_fn.lax_step(s int, a int) RETURNS int
    LANGUAGE sql IMMUTABLE AS 'SELECT coalesce(s, 0) + coalesce(a, 0)';
CREATE FUNCTION intro_fn.final(s int) RETURNS int
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT s';
CREATE AGGREGATE intro_fn.sum_from_zero(int) (SFUNC = int4pl, STYPE = int, INITCOND = '0');
CREATE AGGREGATE intro_fn.largest(int) (SFUNC = int4larger, STYPE = int);
CREATE AGGREGATE intro_fn.lax_sum(int) (SFUNC = intro_fn.lax_step, STYPE = int);
CREATE AGGREGATE intro_fn.finished(int) (
    SFUNC = int4pl, STYPE = int, FINALFUNC = intro_fn.final
);
-- a moving-aggregate implementation (MSFUNC, MINVFUNC), which a window whose frame head
-- moves runs instead of the plain one: from no state, where the plain one starts from 0
CREATE AGGREGATE intro_fn.moving_sum(int) (
    SFUNC = int4pl, STYPE = int, INITCOND = '0',
    MSFUNC = int4pl, MINVFUNC = int4mi, MSTYPE = int
);
-- the same, but its moving implementation runs on every frame: a final function that
-- may write its state (FINALFUNC_MODIFY, none written) and a moving one that doesn't
-- force it (initialize_peragg's "decision forced by safety")
CREATE AGGREGATE intro_fn.forced_sum(int) (
    SFUNC = int4pl, STYPE = int, INITCOND = '0', FINALFUNC_MODIFY = READ_WRITE,
    MSFUNC = int4pl, MINVFUNC = int4mi, MSTYPE = int, MFINALFUNC_MODIFY = READ_ONLY
);
-- pt's comparisons are in lax_ops (created first: the lower OID, the family a row
-- comparison of pt reads and the engine files them under) and in strict_ops (its default
-- class's). lax_ops' comparison support function takes a NULL as equal to any value;
-- strict_ops' is strict
CREATE TYPE intro_fn.pt AS (x int);
CREATE FUNCTION intro_fn.pt_lt(intro_fn.pt, intro_fn.pt) RETURNS bool
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT $1.x < $2.x';
CREATE FUNCTION intro_fn.pt_le(intro_fn.pt, intro_fn.pt) RETURNS bool
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT $1.x <= $2.x';
CREATE FUNCTION intro_fn.pt_eq(intro_fn.pt, intro_fn.pt) RETURNS bool
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT $1.x = $2.x';
CREATE FUNCTION intro_fn.pt_ge(intro_fn.pt, intro_fn.pt) RETURNS bool
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT $1.x >= $2.x';
CREATE FUNCTION intro_fn.pt_gt(intro_fn.pt, intro_fn.pt) RETURNS bool
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT $1.x > $2.x';
CREATE FUNCTION intro_fn.pt_cmp(intro_fn.pt, intro_fn.pt) RETURNS int
    LANGUAGE sql IMMUTABLE STRICT AS 'SELECT btint4cmp($1.x, $2.x)';
CREATE FUNCTION intro_fn.pt_cmp_lax(intro_fn.pt, intro_fn.pt) RETURNS int
    LANGUAGE sql IMMUTABLE AS $$
        SELECT CASE WHEN $1 IS NOT DISTINCT FROM NULL OR $2 IS NOT DISTINCT FROM NULL
            THEN 0 ELSE btint4cmp($1.x, $2.x) END
    $$;
CREATE OPERATOR intro_fn.< (
    LEFTARG = intro_fn.pt, RIGHTARG = intro_fn.pt, FUNCTION = intro_fn.pt_lt
);
CREATE OPERATOR intro_fn.<= (
    LEFTARG = intro_fn.pt, RIGHTARG = intro_fn.pt, FUNCTION = intro_fn.pt_le
);
CREATE OPERATOR intro_fn.= (
    LEFTARG = intro_fn.pt, RIGHTARG = intro_fn.pt, FUNCTION = intro_fn.pt_eq
);
CREATE OPERATOR intro_fn.>= (
    LEFTARG = intro_fn.pt, RIGHTARG = intro_fn.pt, FUNCTION = intro_fn.pt_ge
);
CREATE OPERATOR intro_fn.> (
    LEFTARG = intro_fn.pt, RIGHTARG = intro_fn.pt, FUNCTION = intro_fn.pt_gt
);
CREATE OPERATOR CLASS intro_fn.lax_ops FOR TYPE intro_fn.pt USING btree AS
    OPERATOR 1 intro_fn.<, OPERATOR 2 intro_fn.<=, OPERATOR 3 intro_fn.=,
    OPERATOR 4 intro_fn.>=, OPERATOR 5 intro_fn.>,
    FUNCTION 1 intro_fn.pt_cmp_lax(intro_fn.pt, intro_fn.pt);
CREATE OPERATOR CLASS intro_fn.strict_ops DEFAULT FOR TYPE intro_fn.pt USING btree AS
    OPERATOR 1 intro_fn.<, OPERATOR 2 intro_fn.<=, OPERATOR 3 intro_fn.=,
    OPERATOR 4 intro_fn.>=, OPERATOR 5 intro_fn.>,
    FUNCTION 1 intro_fn.pt_cmp(intro_fn.pt, intro_fn.pt);
