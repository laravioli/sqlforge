-- schema user_eq: a user's = for the constructs that run the type's = the search path finds,
-- NULLIF, CASE x WHEN v and IS DISTINCT FROM (findings H.65), and a case-insensitive
-- collation (session/user_equality.sql, expressions/compared_values.sql). The operators
-- take types the harness's own queries never compare (int with text, a domain over int),
-- so a session with user_eq on its search path reads the data as any other
DROP SCHEMA IF EXISTS user_eq CASCADE;
CREATE SCHEMA user_eq;
CREATE DOMAIN user_eq.dint AS int;
CREATE TABLE user_eq.t (id int NOT NULL, i int, d user_eq.dint, s text, s2 text);
-- not STRICT, and true on a NULL
CREATE FUNCTION user_eq.eq_null(a int, b text) RETURNS boolean LANGUAGE sql IMMUTABLE
    AS $$ SELECT a IS NULL OR b IS NULL OR a::text = b $$;
CREATE OPERATOR user_eq.= (LEFTARG = int, RIGHTARG = text, FUNCTION = user_eq.eq_null);
-- STRICT, and never true: d = d is false
CREATE FUNCTION user_eq.never(a user_eq.dint, b user_eq.dint) RETURNS boolean LANGUAGE sql
    IMMUTABLE STRICT AS $$ SELECT false $$;
CREATE OPERATOR user_eq.= (
    LEFTARG = user_eq.dint, RIGHTARG = user_eq.dint, FUNCTION = user_eq.never
);
-- a row type whose = reads the first field only: (1, NULL) = (1, 1), unlike PostgreSQL's
-- record = (record_eq), which tells a NULL field from a value
CREATE TYPE user_eq.pt AS (a int, b int);
CREATE FUNCTION user_eq.first_equal(x user_eq.pt, y user_eq.pt) RETURNS boolean
    LANGUAGE sql IMMUTABLE STRICT AS $$ SELECT x.a = y.a $$;
CREATE OPERATOR user_eq.= (
    LEFTARG = user_eq.pt, RIGHTARG = user_eq.pt, FUNCTION = user_eq.first_equal
);
-- 'a' = 'A' under it: its = isn't the bytes' equality
CREATE COLLATION user_eq.ci (provider = icu, locale = 'und-u-ks-level2', deterministic = false);
