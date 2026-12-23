-- schema domain_casts: casts to a domain declared NOT NULL, or over one, which PostgreSQL
-- turns into an error on a NULL (expressions/domain_casts.sql, test_introspection_domains.py),
-- and functions whose OUT parameters make a record (expressions/node_types.sql)
DROP SCHEMA IF EXISTS domain_casts CASCADE;
CREATE SCHEMA domain_casts;
CREATE DOMAIN domain_casts.nn AS int NOT NULL;
-- NOT NULL through the domain it is over (typcache.c, load_domaintype_info)
CREATE DOMAIN domain_casts.over_nn AS domain_casts.nn;
-- a CHECK passes on a NULL: VALUE > 0 is NULL, not false
CREATE DOMAIN domain_casts.checked AS int CHECK (VALUE > 0);
CREATE TABLE domain_casts.t (id int NOT NULL, a int);
CREATE FUNCTION domain_casts.pair_out(OUT a int, OUT p fz.pair) LANGUAGE sql
    AS $$ SELECT 1, ROW(2, 'x')::fz.pair $$;
-- a record with a NULL field when x isn't positive: neither IS NULL nor IS NOT NULL
CREATE FUNCTION domain_casts.half_out(x int, OUT a int, OUT b int) LANGUAGE sql
    AS $$ SELECT x, CASE WHEN x > 0 THEN x END $$;
