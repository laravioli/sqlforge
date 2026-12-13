-- schema.table.* in a select list: the columns of a table written without alias, named by its
-- schema (PostgreSQL's ExpandColumnRefStar with refnameNamespaceItem(schema, table)), at its
-- level or an outer one.
-- public.orders: id NN, user_id NN, total ⊤, note ⊤, placed NN, buyer_id ⊤, status NN,
-- shipped_at ⊤. app.orders: id NN, user_id NN, status NN, total ⊤, created_at NN,
-- shipped_at ⊤, coupon ⊤.

-- name: qs_select_list :many
-- expect: NN NN ⊤ ⊤ NN ⊤ NN ⊤
SELECT public.orders.* FROM orders;

-- name: qs_beside_a_join :many
-- expect: NN NN ⊤ ⊤ NN ⊤ NN ⊤ NN
SELECT public.orders.*, u.id FROM orders JOIN users u ON u.id = orders.user_id;

-- name: qs_padded :many
-- expect: NN ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤
-- note: orders padded by the LEFT JOIN
SELECT u.id, public.orders.* FROM users u LEFT JOIN orders ON orders.user_id = u.id;

-- name: qs_other_schema :many
-- expect: NN NN NN ⊤ NN ⊤ ⊤
SELECT app.orders.* FROM app.orders;

-- name: qs_outer_lateral :many
-- expect: NN NN ⊤ ⊤ NN ⊤ NN ⊤
SELECT s.* FROM orders, LATERAL (SELECT public.orders.*) AS s;

-- name: qs_outer_exists :many
-- expect: NN
SELECT users.id FROM users WHERE EXISTS (SELECT public.users.* FROM orders o WHERE o.user_id = users.id);
