-- An outer query's u.* in a subquery's select list: PostgreSQL looks u up level by level, as it
-- does a column (ExpandColumnRefStar, refnameNamespaceItem).
-- orders: id NN, user_id NN, total ⊤, note ⊤, placed NN, buyer_id ⊤, status NN, shipped_at ⊤.

-- name: os_exists :many
-- expect: NN
SELECT u.id FROM users u WHERE EXISTS (SELECT u.* FROM orders o WHERE o.user_id = u.id);

-- name: os_lateral :many
-- expect: NN NN ⊤ ⊤ NN ⊤ NN ⊤
-- note: s's columns are orders' own
SELECT s.* FROM orders o, LATERAL (SELECT o.*) AS s;

-- name: os_lateral_where :many
-- expect: NN NN
-- note: the subquery's WHERE keeps the rows with a total
SELECT s.id, s.total FROM orders o, LATERAL (SELECT o.* WHERE o.total IS NOT NULL) AS s;

-- name: os_lateral_padded :many
-- expect: NN ⊤
-- note: LEFT JOIN LATERAL pads s when its WHERE drops the row
SELECT o.id, s.user_id FROM orders o LEFT JOIN LATERAL (SELECT o.* WHERE o.total > 0) AS s ON true;

-- name: os_two_levels_up :many
-- expect: NN
SELECT o.id FROM orders o WHERE EXISTS (SELECT 1 FROM users u WHERE EXISTS (SELECT o.* FROM users u2 WHERE u2.id = u.id));

-- name: os_inner_hides_outer :many
-- expect: NN
-- note: the subquery's own o (users) hides the outer o (orders): its o.* is users'
SELECT o.id FROM orders o WHERE EXISTS (SELECT o.* FROM users o);

-- name: os_with_item :many
-- expect: NN NN
WITH c AS (SELECT 1 AS a, 2 AS b) SELECT x.* FROM c, LATERAL (SELECT c.*) AS x;

-- name: os_alias_column_list :many
-- expect: NN NN
-- note: the outer item's columns under the names its alias column list gives
SELECT s.* FROM (SELECT o.id, o.user_id FROM orders o) AS p(a, b), LATERAL (SELECT p.*) AS s;

-- name: os_scalar :many
-- expect: NN
-- note: v has one column; the engine takes a scalar subquery as maybe empty (findings B.13)
SELECT (SELECT v.*) FROM (SELECT o.id FROM orders o) v;
