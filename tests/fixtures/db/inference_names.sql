-- name resolution's own schema (test_inference_names.py): every table has id and k, x and
-- y and v repeat across tables, the table t has a column t, the table x has a column a;
-- "M" has two columns "X" and x. test_names loads its own data sets, where each column holds
-- values no other column holds.
DROP SCHEMA IF EXISTS zz_names CASCADE;
CREATE SCHEMA zz_names;
CREATE TABLE zz_names.a (id int NOT NULL, k int, x int, v text);
CREATE TABLE zz_names.b (id int NOT NULL, k int, y int, v text);
CREATE TABLE zz_names.c (id int NOT NULL, k int, x int, y int);
CREATE TABLE zz_names.t (t int, id int NOT NULL, k int);
CREATE TABLE zz_names.x (id int NOT NULL, a int, k int);
CREATE TABLE zz_names."M" ("X" int, x int, id int NOT NULL);
