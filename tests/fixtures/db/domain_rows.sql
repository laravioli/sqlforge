-- the types and table of expressions/domain_rows.sql: a domain over a row type, which
-- PostgreSQL reads with its base's row layout (typcache.c, lookup_rowtype_tupdesc_domain)
DROP SCHEMA IF EXISTS domain_rows CASCADE;
CREATE SCHEMA domain_rows;
CREATE TYPE domain_rows.pr AS (x int, y text);
CREATE DOMAIN domain_rows.dpr AS domain_rows.pr;
-- rd of the domain, r of its base
CREATE TABLE domain_rows.t (id int NOT NULL, rd domain_rows.dpr, r domain_rows.pr);
