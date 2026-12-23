-- search_path: store
-- Real queries, from lnd (a Lightning Network node): https://github.com/lightningnetwork/lnd,
-- commit f428054f8, folder sqldb/sqlc/queries. MIT License, Copyright (C) 2015-2022 Lightning Labs
-- and The Lightning Network Developers. Adapted: its tables and columns replaced by this
-- database's, its structure kept. `-- source:` is the file and the name of the original.

-- name: filter_orders_forward :many
-- source: invoices.sql FilterInvoicesForward
-- expect: NN NN ⊤ NN NN ⊤ ⊤ ⊤ ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO addresses (id, user_id, line1, city, country) VALUES (1, 1, 'a', 'a', 't'); INSERT INTO orders (user_id, cancelled_at) VALUES (1, '2024-01-01'); INSERT INTO orders (user_id, address_id) VALUES (1, 1); INSERT INTO orders (user_id, shipped_at) VALUES (1, '2024-01-01')
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (user_id, placed_at, note, coupon_code) VALUES (1, '2024-01-01', 'a', 'a')
-- witness_params: 1, NULL, '2024-01-01', '2099-01-01', NULL
-- witness_params: 1, NULL, '2024-01-01', '2024-02-01', NULL
SELECT
    orders.*
FROM orders
WHERE id >= :min_id
    AND (NOT :pending_only OR status IN ('pending', 'paid'))
    AND placed_at >= :placed_after
    AND placed_at < :placed_before
ORDER BY id ASC
LIMIT :num_limit;

-- name: orders_pending_settle :many
-- source: invoices.sql FetchPendingSettleInvoices
-- expect: NN NN ⊤ NN NN ⊤ ⊤ ⊤ ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (id, user_id) VALUES (2, 1); INSERT INTO payments (order_id, amount, provider) VALUES (2, '1.50', 'a')
-- witness_params: 1, NULL
SELECT
    orders.*
FROM orders
INNER JOIN (
    SELECT DISTINCT order_id
    FROM payments
    WHERE paid_at IS NULL
) pending_settle ON pending_settle.order_id = orders.id
WHERE orders.id > :id_cursor
ORDER BY orders.id ASC
LIMIT :num_limit;

-- name: orders_shipped_after :many
-- source: invoices.sql FilterInvoicesBySettleIndex
-- expect: NN NN ⊤ NN NN NN ⊤ ⊤ ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (2, 'a@x', 'a'); INSERT INTO addresses (id, user_id, line1, city, country) VALUES (3, 2, 'a', 'a', 'a'); INSERT INTO orders (user_id, address_id, shipped_at, cancelled_at) VALUES (2, 3, '2024-01-01', '2024-01-01'); INSERT INTO orders (user_id, shipped_at, coupon_code) VALUES (2, '2024-01-01', 'a')
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (user_id, shipped_at, note) VALUES (1, '2024-01-01', 'a')
-- witness_params: '2024-01-01', 0, NULL
SELECT
    orders.*
FROM orders
WHERE shipped_at >= :shipped_after
    AND id > :id_cursor
ORDER BY id ASC
LIMIT :num_limit;

-- name: order_item_records :many
-- source: invoices.sql GetInvoiceHTLCCustomRecords
-- expect: NN NN NN ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (2, 'a@x', 'a'); INSERT INTO orders (id, user_id) VALUES (3, 2); INSERT INTO products (id, sku, title, price) VALUES (4, 'a', 'a', '10.00'); INSERT INTO order_items (order_id, product_id, qty, unit_price) VALUES (3, 4, 1, '100.00')
-- witness_params: 2
SELECT oi.order_id, title, qty, discount
FROM orders o
JOIN order_items oi ON o.id = oi.order_id
JOIN products p ON p.id = oi.product_id
WHERE o.user_id = :user_id;

-- name: filter_orders_with_payment :many
-- source: payments.sql FilterPayments
-- expect: NN NN ⊤ NN NN ⊤ ⊤ ⊤ ⊤ ⊤ ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO addresses (id, user_id, line1, city, country) VALUES (2, 1, 'a', 'a', 'b'); INSERT INTO orders (id, user_id, placed_at, shipped_at, cancelled_at) VALUES (1, 1, '2024-01-01', '2024-01-01', '2024-01-01'); INSERT INTO orders (id, user_id, address_id, placed_at, note, coupon_code) VALUES (2, 1, 2, '2024-01-01', 'a', 'a'); INSERT INTO payments (order_id, amount, provider, failure_reason) VALUES (2, '0.00', 'a', 'a')
-- witness_params: NULL, NULL, '2024-01-01', '2024-01-01', NULL, NULL
SELECT
    o.*,
    p.provider AS "provider",
    p.failure_reason AS "failure_reason"
FROM orders o
LEFT JOIN payments p ON p.order_id = o.id
WHERE o.id > COALESCE(:index_offset_get, -1)
    AND o.id < COALESCE(:index_offset_let, 9223372036854775807)
    AND o.placed_at >= :placed_after
    AND o.placed_at <= :placed_before
    AND (
        p.provider = :provider OR
        :provider IS NULL OR p.provider IS NULL
    )
ORDER BY o.id ASC
LIMIT :num_limit;

-- name: attempts_of_orders :many
-- source: payments.sql FetchHtlcAttemptsForPayments
-- expect: NN NN NN ⊤ ⊤ ⊤ ⊤ ⊤ ⊤
SELECT
    o.id,
    o.user_id,
    o.placed_at,
    o.note,
    p.id AS payment_id,
    p.amount,
    p.provider,
    p.paid_at,
    p.refunded
FROM orders o
LEFT JOIN payments p ON p.order_id = o.id
WHERE o.id IN (:first_id, :second_id)
ORDER BY o.id ASC, p.paid_at ASC;

-- name: non_terminal_orders :many
-- source: payments.sql FetchNonTerminalPayments
-- expect: NN NN NN ⊤ ⊤ ⊤
SELECT
    o.id,
    o.placed_at,
    o.status,
    o.cancelled_at,
    a.city,
    a.zip
FROM orders o
LEFT JOIN addresses a
    ON a.id = o.address_id
WHERE o.id > :id_cursor
AND (
    (
        o.cancelled_at IS NULL
        AND NOT EXISTS (
            SELECT 1
            FROM order_items oi
            JOIN products p
                ON p.id = oi.product_id
            WHERE oi.order_id = o.id
            AND p.stock = 0
        )
    )
    OR EXISTS (
        SELECT 1
        FROM order_items oi
        WHERE oi.order_id = o.id
        AND NOT EXISTS (
            SELECT 1
            FROM payments p
            WHERE p.order_id = oi.order_id
        )
    )
)
ORDER BY o.id ASC
LIMIT :num_limit;

-- name: orders_with_everything :many
-- source: payments.sql FetchHopsForAttempts
-- expect: NN NN NN ⊤ ⊤ ⊤ ⊤ ⊤ ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (2, 'a@x', 'a'); INSERT INTO coupons (code, percent_off) VALUES ('a', 1); INSERT INTO orders (id, user_id, coupon_code) VALUES (5, 2, 'a')
-- witness_params: '{5}'
SELECT
    o.id,
    o.status,
    o.placed_at,
    a.city AS address_city,
    a.country AS address_country,
    p.amount AS payment_amount,
    p.paid_at AS payment_paid_at,
    c.percent_off AS coupon_percent_off,
    c.valid_until AS coupon_valid_until
FROM orders o
LEFT JOIN addresses a ON a.id = o.address_id
LEFT JOIN payments p ON p.order_id = o.id
LEFT JOIN coupons c ON c.code = o.coupon_code
WHERE o.id = ANY(:order_ids::bigint[])
ORDER BY o.user_id ASC, o.id ASC;

-- name: orders_with_payment_count :many
-- source: payments.sql FetchPaymentsByIDsMig
-- expect: NN NN NN ⊤ NN
SELECT
    o.id,
    o.placed_at,
    o.status,
    o.note,
    COUNT(p.id) AS payment_count
FROM orders o
LEFT JOIN payments p ON p.order_id = o.id
WHERE o.id = ANY(:order_ids::bigint[])
GROUP BY o.id, o.placed_at, o.status, o.note
ORDER BY o.id ASC;

-- name: first_unresolved_payment :one
-- source: payments.sql FetchHtlcAttemptResolutionsForPayments
-- expect: NN ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (id, user_id) VALUES (1, 1); INSERT INTO payments (order_id, amount, provider, failure_reason) VALUES (1, '0.00', 'a', 'a')
-- witness_params: 1
SELECT
    o.id,
    p.failure_reason
FROM orders o
LEFT JOIN payments p ON p.order_id = o.id
WHERE o.id IN (:order_id);

-- name: next_counter_value :one
-- source: invoices.sql NextInvoiceSettleIndex
-- engine: bypass
-- expect: NN
-- witness: INSERT INTO public.counters (key) VALUES ('settle_index')
UPDATE public.counters
SET value = value + 1
WHERE key = 'settle_index'
RETURNING value;

-- name: settle_order :one
-- source: invoices.sql UpdateInvoiceState
-- engine: bypass
-- expect: NN NN ⊤ NN NN ⊤ ⊤ ⊤ ⊤
-- witness: INSERT INTO users (id, email, name, nickname) VALUES (1, 'a@x', 'a', 'n'); INSERT INTO addresses (id, user_id, line1, city, zip, country) VALUES (1, 1, 'l', 'c', 'z', 'fr'); INSERT INTO orders (id, user_id, address_id, cancelled_at) VALUES (1, 1, 1, '2024-01-01')
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (id, user_id) VALUES (1, 1)
-- witness_params: 'paid', 'n', 'c', '2024-01-01', 1
-- witness_params: 'paid', NULL, NULL, NULL, 1
UPDATE orders
SET status = :status,
    note = COALESCE(note, :note),
    coupon_code = COALESCE(coupon_code, :coupon_code),
    shipped_at = COALESCE(shipped_at, :shipped_at)
WHERE id = :id
RETURNING *;

-- name: insert_order :one
-- source: payments.sql InsertPayment
-- engine: bypass
-- expect: NN NUL
-- note: when creating an order there is no cancellation date yet: it is set to NULL
INSERT INTO orders (
    user_id,
    note,
    cancelled_at
)
VALUES (
    :user_id,
    :note,
    NULL
)
RETURNING id, cancelled_at;
