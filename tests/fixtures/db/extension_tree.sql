-- the objects of test_extension_tree.py (specific/extension_tree.sql): a table with an
-- identity and a default, a view over it, and three tables whose INSERT a rule rewrites
-- (DO ALSO, DO INSTEAD, DO INSTEAD NOTHING)
DROP SCHEMA IF EXISTS tree_ext CASCADE;
CREATE SCHEMA tree_ext;
CREATE TABLE tree_ext.item (
    id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, note text DEFAULT 'none', label text
);
CREATE VIEW tree_ext.labelled AS
SELECT i.id, i.label FROM tree_ext.item i WHERE i.label IS NOT NULL;
CREATE TABLE tree_ext.log (id serial PRIMARY KEY, what text);
-- DO ALSO: the INSERT itself runs, then the rule's
CREATE TABLE tree_ext.also (id int);
CREATE RULE also_log AS ON INSERT TO tree_ext.also
DO ALSO INSERT INTO tree_ext.log (what) VALUES ('also');
-- DO INSTEAD: only the rule's INSERT runs, and its RETURNING is the statement's
CREATE TABLE tree_ext.instead (id int);
CREATE RULE instead_log AS ON INSERT TO tree_ext.instead
DO INSTEAD INSERT INTO tree_ext.log (what) VALUES ('instead') RETURNING log.id;
-- DO INSTEAD NOTHING: no query runs
CREATE TABLE tree_ext.nothing (id int);
CREATE RULE nothing_at_all AS ON INSERT TO tree_ext.nothing DO INSTEAD NOTHING;
