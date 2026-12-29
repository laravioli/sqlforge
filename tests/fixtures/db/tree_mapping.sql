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
-- inheritance, then a column added to the parent: child is (a, b, c, d), parent (a, b, d),
-- so parent's d is attribute 3 and child's 3 is c (a set operation's sides,
-- types_and_rows.sql)
CREATE TABLE tree_map.parent (a int NOT NULL, b int);
CREATE TABLE tree_map.child (c int NOT NULL) INHERITS (tree_map.parent);
ALTER TABLE tree_map.parent ADD COLUMN d int;
-- a dropped last column (no hole in the numbers) and a dropped middle one: ROW(...)::t holds
-- a NULL constant there (types_and_rows.sql)
CREATE TABLE tree_map.last_gone (a int NOT NULL, b int NOT NULL, c int);
ALTER TABLE tree_map.last_gone DROP COLUMN c;
CREATE TABLE tree_map.mid_gone (a int NOT NULL, x int, b int NOT NULL);
ALTER TABLE tree_map.mid_gone DROP COLUMN x;
-- a join stored in a view, then a column dropped from one side: the view's join keeps a NULL
-- in its place (AcquireRewriteLocks), and no dependency stops the drop, though the view tests
-- the join's whole row
CREATE TABLE tree_map.join_left (x int NOT NULL, y int);
CREATE TABLE tree_map.join_right (z int NOT NULL);
CREATE VIEW tree_map.joined AS
    SELECT j.x FROM (tree_map.join_left JOIN tree_map.join_right ON true) AS j
    WHERE j IS NOT NULL;
ALTER TABLE tree_map.join_left DROP COLUMN y;
