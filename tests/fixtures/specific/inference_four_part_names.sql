-- catalog.schema.table.column and catalog.schema.table.*: PostgreSQL accepts them for the
-- current database only, so the test database is named sqlforge_tests
-- (test_inference_four_part_names.py: each claim exactly as written)
-- orders: id NN, user_id NN, total ⊤, note ⊤, placed NN, buyer_id ⊤, status NN, shipped_at ⊤

-- name: column :many
-- expect: NN ⊤
SELECT "sqlforge_tests".public.orders.id, "sqlforge_tests".public.orders.total FROM orders;

-- name: star :many
-- expect: NN NN ⊤ ⊤ NN ⊤ NN ⊤
SELECT "sqlforge_tests".public.orders.* FROM orders;

-- name: star_in_a_cast :many
-- expect: NN
SELECT "sqlforge_tests".public.orders.*::orders FROM orders;

-- name: star_field :many
-- expect: NN
SELECT ("sqlforge_tests".public.orders.*).user_id FROM orders;

-- name: from_with_catalog :many
-- expect: NN
SELECT "sqlforge_tests".public.orders.status FROM "sqlforge_tests".public.orders;

-- name: aliased_from_with_catalog :many
-- expect: NN
SELECT o.placed FROM "sqlforge_tests".public.orders AS o;

-- name: padded :many
-- expect: NN ⊤
SELECT u.id, "sqlforge_tests".public.orders.id FROM users u LEFT JOIN orders ON orders.user_id = u.id;

-- name: outer :many
-- expect: ⊤
SELECT s.t FROM orders, LATERAL (SELECT "sqlforge_tests".public.orders.total AS t) AS s;

-- name: outer_star :many
-- expect: NN NN ⊤ ⊤ NN ⊤ NN ⊤
SELECT s.* FROM orders, LATERAL (SELECT "sqlforge_tests".public.orders.*) AS s;
