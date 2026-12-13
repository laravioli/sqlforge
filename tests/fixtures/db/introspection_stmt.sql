-- the edge cases of introspection's catalog statements (test_introspection_stmt.py):
-- domains over domains (over a base type, an array, a composite, a range), an array domain,
-- a range type of its own and its multirange, enums, a view, a materialized view, a
-- sequence, a dropped column
DROP SCHEMA IF EXISTS intro CASCADE;
CREATE SCHEMA intro;
-- domains over domains: over a base type (three levels), an array, a composite, a range
CREATE DOMAIN intro.pos AS int CHECK (VALUE > 0);
CREATE DOMAIN intro.small_pos AS intro.pos CHECK (VALUE < 100);
CREATE DOMAIN intro.tiny_pos AS intro.small_pos CHECK (VALUE < 10);
CREATE DOMAIN intro.ints AS int[];
CREATE DOMAIN intro.pos_list AS intro.pos[];
CREATE TYPE intro.pair AS (a int, b text);
CREATE DOMAIN intro.dpair AS intro.pair;
CREATE DOMAIN intro.ddpair AS intro.dpair;
-- a range type of its own: PostgreSQL also makes its multirange, intro.floatmultirange
CREATE TYPE intro.floatrange AS RANGE (subtype = float8);
CREATE DOMAIN intro.drange AS intro.floatrange;
-- enums: a value added later before another one, an enum without values
CREATE TYPE intro.mood AS ENUM ('sad', 'happy');
ALTER TYPE intro.mood ADD VALUE 'ok' BEFORE 'happy';
CREATE TYPE intro.blank AS ENUM ();
-- a table of all of them with a dropped column; a view, a materialized view, a sequence
CREATE TABLE intro.t (
    id int NOT NULL, gone int, p intro.tiny_pos, ps intro.pos_list, d intro.ddpair,
    fr intro.floatrange, fm intro.floatmultirange, im int4multirange, m intro.mood,
    nn intro.tiny_pos NOT NULL, ar intro.ints
);
ALTER TABLE intro.t DROP COLUMN gone;
CREATE VIEW intro.v AS SELECT t.id, t.p, upper(t.fr) AS u FROM intro.t;
CREATE MATERIALIZED VIEW intro.mv AS SELECT t.id FROM intro.t;
CREATE SEQUENCE intro.seq;
