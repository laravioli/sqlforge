-- the views of grammar/rewritten_nodes.sql, whose statements get nodes only the rewriter
-- adds: a view WITH CHECK OPTION, a view with a computed column
DROP SCHEMA IF EXISTS tree_nodes CASCADE;
CREATE SCHEMA tree_nodes;
CREATE TABLE tree_nodes.base (id int PRIMARY KEY, label text);
CREATE VIEW tree_nodes.checked AS
SELECT b.id, b.label FROM tree_nodes.base b WHERE b.label IS NOT NULL WITH CHECK OPTION;
CREATE VIEW tree_nodes.computed AS
SELECT b.id, upper(b.label) AS up, b.label FROM tree_nodes.base b;
