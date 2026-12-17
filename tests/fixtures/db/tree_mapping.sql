-- the tables of expressions/tree_mapping.sql: what PostgreSQL's tree numbers or casts in ways
-- the engine must follow (a dropped column keeps its number, varchar is cast to text...)
DROP SCHEMA IF EXISTS tree_map CASCADE;
CREATE SCHEMA tree_map;
-- a dropped column: the columns after it keep their numbers (attnum)
CREATE TABLE tree_map.holes (id int NOT NULL, gone int, maybe text, sure text NOT NULL);
ALTER TABLE tree_map.holes DROP COLUMN gone;
-- a dropped attribute of a composite type: the same for its fields
CREATE TYPE tree_map.pair AS (a int, gone int, b text);
ALTER TYPE tree_map.pair DROP ATTRIBUTE gone;
CREATE TABLE tree_map.pairs (id int NOT NULL, p tree_map.pair, sure tree_map.pair NOT NULL);
-- varchar columns: PostgreSQL relabels them as text where text is wanted
CREATE TABLE tree_map.names (id int NOT NULL, nick varchar(20) NOT NULL, full_name varchar(80));
-- a primary key: grouped by it, the other columns may be read as they are (group_by.sql)
CREATE TABLE tree_map.keyed (id int PRIMARY KEY, label text NOT NULL, note text);
