-- requires: pg18
-- PostgreSQL 18 only: NOT NULL constraints that do not hold for every row the engine reads.
-- Loaded after schema.sql on PostgreSQL 18 (its requires line); on an older server
-- the tables keep the plain definitions of schema.sql and the cases marked `-- requires: pg18` are skipped.

-- a NOT NULL added NOT VALID: attnotnull is true, the row stored before it holds a NULL
DROP TABLE fz.nv;
CREATE TABLE fz.nv (a int, b text NOT NULL);
INSERT INTO fz.nv VALUES (NULL, 'x');
ALTER TABLE fz.nv ADD CONSTRAINT nv_a_nn NOT NULL a NOT VALID;
INSERT INTO fz.nv VALUES (1, 'y');

-- a NOT NULL that the child table does not inherit: SELECT a FROM fz.par reads fz.chi's NULLs
DROP TABLE fz.chi, fz.par;
CREATE TABLE fz.par (a int NOT NULL NO INHERIT, b text NOT NULL);
CREATE TABLE fz.chi () INHERITS (fz.par);
INSERT INTO fz.par VALUES (1, 'p');
INSERT INTO fz.chi VALUES (NULL, 'c');

-- the same NOT VALID constraint on the DML suite's table
INSERT INTO public.legacy VALUES (1, NULL), (2, 'b');
ALTER TABLE public.legacy ADD CONSTRAINT legacy_code_nn NOT NULL code NOT VALID;
