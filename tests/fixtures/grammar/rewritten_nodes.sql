-- statements whose tree holds a node only the rewriter adds (test_tree_nodes.py reads
-- every class), on schema tree_nodes (db/rewritten_nodes.sql)

-- name: insert_checked :exec
-- note: the view's WITH CHECK OPTION comes as a WithCheckOption
INSERT INTO tree_nodes.checked VALUES (:id, :label);

-- name: returning_computed :many
-- requires: pg18
-- engine: bypass
-- note: old.up and new.up through the view are each a ReturningExpr, NULL when there is
-- no such row
UPDATE tree_nodes.computed SET label = :label WHERE id = :id RETURNING old.up, new.up;
