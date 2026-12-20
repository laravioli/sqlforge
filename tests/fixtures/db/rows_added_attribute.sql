-- the view of expressions/rows_added_attribute.sql: it stores ROW(1, 2)::pt, and pt
-- gains an attribute after it. The view keeps its two arguments; PostgreSQL fills the
-- third attribute with NULL (ExecInitExprRec)
DROP SCHEMA IF EXISTS rows_added CASCADE;
CREATE SCHEMA rows_added;
CREATE TYPE rows_added.pt AS (a int, b int);
CREATE VIEW rows_added.vrow AS SELECT ROW(1, 2)::rows_added.pt AS r;
ALTER TYPE rows_added.pt ADD ATTRIBUTE c int;
