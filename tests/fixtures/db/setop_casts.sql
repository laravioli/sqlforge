-- the types and tables of expressions/setop_casts.sql: a set operation's branch of another
-- type than its column, which the planner casts on top of the branch (findings H.70)
DROP SCHEMA IF EXISTS setop_casts CASCADE;
CREATE SCHEMA setop_casts;
-- a user's implicit casts whose function returns NULL, between two enums and between two
-- row types
CREATE TYPE setop_casts.e1 AS ENUM ('x', 'z');
CREATE TYPE setop_casts.e2 AS ENUM ('y');
CREATE FUNCTION setop_casts.g(setop_casts.e1) RETURNS setop_casts.e2
    LANGUAGE sql AS 'SELECT NULL::setop_casts.e2';
CREATE CAST (setop_casts.e1 AS setop_casts.e2)
    WITH FUNCTION setop_casts.g(setop_casts.e1) AS IMPLICIT;
CREATE TYPE setop_casts.big AS (a int, b int);
CREATE TYPE setop_casts.small AS (a int);
CREATE FUNCTION setop_casts.f(setop_casts.big) RETURNS setop_casts.small
    LANGUAGE sql AS 'SELECT NULL::setop_casts.small';
CREATE CAST (setop_casts.big AS setop_casts.small)
    WITH FUNCTION setop_casts.f(setop_casts.big) AS IMPLICIT;
-- a user's implicit cast whose function gives NULL from some values only: k('p') is 'r',
-- k('q') NULL
CREATE TYPE setop_casts.e3 AS ENUM ('p', 'q');
CREATE TYPE setop_casts.e4 AS ENUM ('r');
CREATE FUNCTION setop_casts.k(setop_casts.e3) RETURNS setop_casts.e4
    LANGUAGE sql AS $$SELECT CASE WHEN $1 = 'p' THEN 'r'::setop_casts.e4 END$$;
CREATE CAST (setop_casts.e3 AS setop_casts.e4)
    WITH FUNCTION setop_casts.k(setop_casts.e3) AS IMPLICIT;
-- a domain over text: a branch of it under a text column is relabeled, its NULL kept
CREATE DOMAIN setop_casts.code AS text;
CREATE TABLE setop_casts.items (
    id int NOT NULL, code setop_casts.code NOT NULL, note setop_casts.code
);
-- inheritance on three levels, then a column added to the top: parent (a, b, d), child
-- (a, b, c, d), grandchild (a, b, c, e, d). A row read as an ancestor's is converted by
-- name: parent's d is its field 3, child's and grandchild's field 3 is c, NOT NULL
CREATE TABLE setop_casts.parent (a int NOT NULL, b int);
CREATE TABLE setop_casts.child (c int NOT NULL) INHERITS (setop_casts.parent);
CREATE TABLE setop_casts.grandchild (e int) INHERITS (setop_casts.child);
ALTER TABLE setop_casts.parent ADD COLUMN d int;
-- a view whose set operation needs a cast: the rewriter inlines it as a subquery
CREATE VIEW setop_casts.mixed AS
    SELECT 'y'::setop_casts.e2 AS v UNION ALL SELECT 'x'::setop_casts.e1;
