-- schema truths, for expressions/boolean_truths.sql: a view whose columns are tests and
-- booleans of pz.t, two domains over boolean, one NOT NULL
DROP SCHEMA IF EXISTS truths CASCADE;
CREATE SCHEMA truths;
CREATE DOMAIN truths.flag AS boolean;
CREATE DOMAIN truths.nnflag AS boolean NOT NULL;
CREATE VIEW truths.flags AS
SELECT t.id, t.a, t.a IS NOT NULL AS has_a, t.f, CASE WHEN t.f THEN 1 END AS one FROM pz.t t;
