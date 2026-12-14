-- the statements test_extension_tree.py asks the sqlforge_tree extension for (pg_extension/), on
-- schema tree_ext (db/extension_tree.sql): a query of each kind, the three kinds of rule, and
-- statements that are no query

-- name: select_param :many
-- expect: NN ⊤
-- note: the parameter's type is analysis's, as the prepare's
SELECT i.id, i.label FROM tree_ext.item i WHERE i.id = :id;

-- name: select_view :many
-- expect: NN NN
-- note: the view comes inline, its filter with it
SELECT l.id, l.label FROM tree_ext.labelled l;

-- name: insert_defaults :one
-- engine: bypass
-- note: the rewriter fills in the identity and the default
INSERT INTO tree_ext.item (label) VALUES (:label) RETURNING *;

-- name: insert_also :exec
-- note: the INSERT itself is the statement's query, the rule's comes after
INSERT INTO tree_ext.also VALUES (1);

-- name: insert_instead :one
-- engine: bypass
-- note: the rule's INSERT is the statement's query, with the rule's RETURNING
INSERT INTO tree_ext.instead VALUES (1) RETURNING *;

-- name: insert_nothing :exec
-- note: no query is left
INSERT INTO tree_ext.nothing VALUES (1);

-- name: set_work_mem :exec
-- note: a utility statement is no query
SET work_mem = '64MB';

-- name: explain :many
-- engine: bypass
-- note: a utility statement that returns rows is no query either
EXPLAIN SELECT 1;
