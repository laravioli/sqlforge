-- search_path: store
-- Real queries, from docs.rs (the documentation host of Rust's crates):
-- https://github.com/rust-lang/docs.rs, commit 763dadd3a, folder .sqlx (sqlx keeps each query of
-- the code there). MIT License, Copyright (c) 2016 Onur Aslan. Adapted: its tables and columns
-- replaced by this database's (a crate is a user, its releases the user's orders, a release's
-- builds the order's payments), its structure kept. The queries have no name in the original.

-- name: payment_provider :one
-- expect: NN
-- witness: INSERT INTO users (id, email, name) VALUES (2, 'a@x', 'a'); INSERT INTO orders (id, user_id, coupon_code) VALUES (1, 2, 'a@x'); INSERT INTO payments (order_id, amount, provider) VALUES (1, '1.50', 'a')
-- witness_params: 'a@x', 'a@x'
SELECT provider AS "provider!"
FROM users
INNER JOIN orders ON users.id = orders.user_id
INNER JOIN payments ON orders.id = payments.order_id
WHERE users.email = :email AND orders.coupon_code = :coupon_code;

-- name: payments_of_order :many
-- expect: ⊤ ⊤ NN NN ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (id, user_id, status, coupon_code) VALUES (1, 1, 'paid', 'c'), (2, 1, 'paid', NULL); INSERT INTO payments (order_id, amount, provider, paid_at, failure_reason) VALUES (1, 1, 'card', '2024-01-01', 'r'), (2, 1, 'card', NULL, NULL)
-- witness_params: 'a', 'paid'
SELECT
    paid_at,
    failure_reason,
    provider,
    amount,
    coupon_code
FROM users AS u
INNER JOIN orders AS o ON u.id = o.user_id
INNER JOIN payments AS p ON p.order_id = o.id
WHERE u.name = :name AND o.status = :status;

-- name: average_delay :one
-- expect: ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (id, user_id, shipped_at) VALUES (1, 1, '2024-01-01'); INSERT INTO payments (order_id, amount, provider) VALUES (1, '0.00', 'card')
-- witness_params: 1
SELECT AVG(o.shipped_at - o.placed_at) AS "duration?"
FROM users AS u
INNER JOIN orders AS o ON u.id = o.user_id
INNER JOIN payments AS p ON o.id = p.order_id
WHERE u.id = :user_id
    AND p.provider = 'card'
    AND o.shipped_at IS NOT NULL;

-- name: total_of_last_payments :one
-- expect: NN
SELECT COALESCE(SUM(p.amount), 0)::BIGINT AS "total!"
FROM orders o
JOIN (
    SELECT DISTINCT ON (order_id) order_id, amount
    FROM payments
    WHERE refunded = FALSE
    ORDER BY order_id, id DESC
) p ON p.order_id = o.id
WHERE o.status = 'paid';

-- name: shipping_cities :many
-- expect: NN NN
SELECT
    u.name AS "name",
    a.zip AS "zip!"
FROM users AS u
INNER JOIN orders AS o ON o.user_id = u.id
INNER JOIN addresses AS a ON o.address_id = a.id
WHERE a.zip IS NOT NULL;

-- name: orders_with_refund :many
-- expect: NN NN NN
SELECT
    o.id AS "order_id",
    u.name AS "name",
    o.placed_at AS "placed_at"
FROM users AS u
INNER JOIN orders AS o ON u.id = o.user_id
WHERE EXISTS (
    SELECT 1
    FROM payments AS p
    WHERE p.order_id = o.id AND p.refunded = :refunded
)
ORDER BY o.id
LIMIT :num_limit;

-- name: next_order_to_ship :one
-- expect: NN NN NN ⊤
-- note: a job queue's pop: the row stays locked, those another worker locked are skipped
SELECT
    id,
    user_id,
    status,
    shipped_at
FROM orders
WHERE (shipped_at IS NULL OR shipped_at < NOW() - :delay::interval)
    AND id <= :max_id
ORDER BY status ASC, placed_at ASC, id ASC
LIMIT 1
FOR UPDATE SKIP LOCKED;

-- name: latest_payment :one
-- expect: ⊤ ⊤ ⊤
SELECT
    orders.note,
    payments.id AS "latest_payment_id?",
    payments.paid_at AS "latest_paid_at?"
FROM orders
LEFT JOIN LATERAL (
    SELECT id, paid_at
    FROM payments
    WHERE payments.order_id = orders.id AND payments.refunded = FALSE
    ORDER BY payments.paid_at DESC
    LIMIT 1
) AS payments ON true
WHERE orders.id = :order_id;

-- name: orders_without_coupon :many
-- expect: NN NN
SELECT
    u.name AS "name",
    o.status AS "status"
FROM payments AS p
INNER JOIN orders AS o ON o.id = p.order_id
INNER JOIN users AS u ON o.user_id = u.id
WHERE p.refunded = TRUE
    AND NOT EXISTS (
        SELECT 1
        FROM coupons AS c
        WHERE c.code = o.coupon_code AND c.percent_off = o.id
    )
ORDER BY p.paid_at ASC
LIMIT :num_limit;

-- name: orders_other_than_first :many
-- expect: NN NN
SELECT
    u.name AS "name",
    o.id AS "order_id"
FROM payments AS p
INNER JOIN orders AS o ON o.id = p.order_id
INNER JOIN users AS u ON u.id = o.user_id
WHERE p.refunded = FALSE
    AND o.id IS DISTINCT FROM u.referrer_id
    AND NOT EXISTS (
        SELECT 1
        FROM coupons AS c
        WHERE c.code = o.coupon_code
    )
ORDER BY p.paid_at ASC;

-- name: orders_and_coupons :many
-- expect: ⊤ ⊤ ⊤
SELECT
    code AS "code",
    status,
    placed_at
FROM (
    SELECT
        orders.coupon_code AS code,
        orders.status,
        orders.placed_at
    FROM users
    INNER JOIN orders ON orders.user_id = users.id
    WHERE users.name = :name

    UNION ALL

    SELECT
        coupons.code,
        NULL AS status,
        NULL AS placed_at
    FROM coupons
    LEFT OUTER JOIN orders ON orders.coupon_code = coupons.code
    LEFT OUTER JOIN users ON (
        users.id = orders.user_id AND
        users.name = :name
    )
    WHERE users.id IS NULL OR orders.id IS NULL
) AS inp;

-- name: codes_and_owners :many
-- expect: NN NN ⊤ ⊤
SELECT
    name AS "name!",
    code AS "code!",
    status,
    placed_at
FROM (
    SELECT
        users.name,
        orders.coupon_code AS code,
        orders.status,
        orders.placed_at
    FROM users
    INNER JOIN orders ON orders.user_id = users.id
    WHERE orders.coupon_code IS NOT NULL

    UNION ALL

    SELECT
        coupons.code AS name,
        coupons.code,
        NULL AS status,
        NULL AS placed_at
    FROM coupons
    LEFT OUTER JOIN orders ON orders.coupon_code = coupons.code
    WHERE orders.id IS NULL
) AS inp
ORDER BY name;

-- name: order_with_latest_payment :one
-- expect: NN NN ⊤ ⊤ ⊤ ⊤ ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (id, user_id, status, note, shipped_at, coupon_code) VALUES (1, 1, 'paid', 'n', '2024-01-01', 'c'), (2, 1, 'paid', NULL, NULL, NULL); INSERT INTO payments (order_id, amount, provider) VALUES (1, 1, 'card')
-- witness_params: 'a', 'paid'
SELECT
    users.name AS "name",
    orders.status,
    orders.note,
    orders.shipped_at,
    orders.coupon_code,
    payments.id AS "latest_payment_id?",
    payments.provider AS "latest_provider?"
FROM orders
INNER JOIN users ON users.id = orders.user_id
LEFT JOIN LATERAL (
    SELECT *
    FROM payments
    WHERE payments.order_id = orders.id AND payments.refunded = FALSE
    ORDER BY payments.paid_at DESC
    LIMIT 1
) AS payments ON true
WHERE users.name = :name AND orders.status = :status;

-- name: orders_of_user :many
-- expect: NN NN ⊤ NN NN
SELECT
    orders.id AS "id",
    orders.status AS "status",
    orders.shipped_at,
    addresses.is_default,
    COALESCE(orders.id = users.referrer_id, false) AS "is_referred!"
FROM orders
INNER JOIN addresses ON orders.address_id = addresses.id
INNER JOIN users ON orders.user_id = users.id
WHERE orders.user_id = :user_id;

-- name: a_random_customer :one
-- expect: NN ⊤ NN
-- witness: ALTER SEQUENCE users_id_seq RESTART; INSERT INTO users (id, email, name, nickname) VALUES (1, 'a@x', 'a', 'n'); INSERT INTO orders (user_id) VALUES (1)
-- witness: ALTER SEQUENCE users_id_seq RESTART; INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (user_id) VALUES (1)
-- witness_params: 1
WITH params AS (
    -- get maximum possible id-value in users-table
    SELECT last_value AS max_id
    FROM users_id_seq
)
SELECT
    users.name AS "name",
    users.nickname AS "nickname",
    orders.placed_at
FROM (
    -- generate random numbers in the ID-range.
    SELECT DISTINCT 1 + trunc(random() * params.max_id)::INTEGER AS id
    FROM params, generate_series(1, :n)
) AS r
INNER JOIN users ON r.id = users.id
INNER JOIN orders ON users.id = orders.user_id
WHERE orders.cancelled_at IS NULL
LIMIT 1;

-- name: order_with_items :one
-- expect: NN ⊤ NN ⊤[NN]
-- witness: INSERT INTO users (id, email, name) VALUES (2, 'a@x', 'a'); INSERT INTO orders (id, user_id, note) VALUES (3, 2, 'a'); INSERT INTO products (id, sku, title, price) VALUES (4, 'a', 'a', '10.00'); INSERT INTO order_items (order_id, product_id, qty, unit_price) VALUES (3, 4, 1, 1)
-- witness: INSERT INTO users (id, email, name) VALUES (2, 'a@x', 'a'); INSERT INTO orders (id, user_id) VALUES (1, 2)
-- witness_params: 3, 'a'
-- witness_params: 1, 'a'
-- note: array_agg over the ordered items: NULL for an order without one, else rows, never NULL
SELECT
    orders.status AS "status",
    orders.note,
    COALESCE(orders.shipped_at, orders.placed_at) AS last_change,
    (
        SELECT array_agg(row(items.product_id, items.qty))
        FROM (
            SELECT product_id, qty
            FROM order_items
            WHERE order_items.order_id = orders.id
            ORDER BY product_id
        ) items
    ) AS "items"
FROM orders
INNER JOIN users ON orders.user_id = users.id
WHERE orders.id = :order_id AND users.name = :name;

-- name: users_with_open_orders :many
-- expect: NN NN ⊤ NN ⊤ NN
SELECT
    users.name AS "name",
    orders.status AS "status",
    orders.note,
    payments.provider,
    addresses.city AS "city?",
    EXISTS (
        SELECT 1
        FROM orders AS all_orders
        WHERE all_orders.user_id = users.id AND all_orders.cancelled_at IS NULL
    ) AS has_open_orders
FROM users
INNER JOIN orders ON orders.user_id = users.id
INNER JOIN payments ON orders.id = payments.order_id
LEFT JOIN addresses ON orders.address_id = addresses.id
WHERE users.name = ANY(:names) AND payments.provider <> 'in_progress';

-- name: user_by_name_or_referrer :many
-- expect: NN NN NN NN ⊤ NN
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (user_id, coupon_code) VALUES (1, 'a'); INSERT INTO orders (user_id, shipped_at, coupon_code) VALUES (1, '2024-01-01', 'a')
-- witness_params: 'a', 'a'
SELECT
    users.id AS "user_id",
    users.name AS "name",
    orders.id AS "order_id",
    orders.status AS "status",
    orders.shipped_at,
    COALESCE(orders.id = users.referrer_id, false) AS "is_referred!"
FROM users
INNER JOIN orders ON orders.user_id = users.id
WHERE lower(users.name) = lower(:name)
    AND (orders.coupon_code = :coupon_code OR orders.id = users.referrer_id);

-- name: orders_in_progress :many
-- expect: NN NN ⊤ ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (user_id, status, shipped_at) VALUES (1, 'shipped', '2024-01-01'); INSERT INTO orders (user_id) VALUES (1)
SELECT
    users.name AS "name",
    orders.id AS "order_id",
    CASE
        WHEN orders.shipped_at IS NULL THEN NULL
        ELSE (CURRENT_TIMESTAMP - orders.shipped_at)
    END AS "elapsed",
    (
        SELECT AVG(prev_orders.shipped_at - prev_orders.placed_at)
        FROM users AS prev_users
        INNER JOIN orders AS prev_orders ON prev_users.id = prev_orders.user_id
        WHERE prev_users.id = orders.user_id
            AND prev_orders.id <> orders.id
            AND prev_orders.status = 'shipped'
            AND prev_orders.shipped_at IS NOT NULL
    ) AS "average_duration"
FROM orders
INNER JOIN users ON orders.user_id = users.id
WHERE orders.status = 'pending'
ORDER BY orders.id ASC;

-- name: orders_per_day :many
-- expect: NN NN NN
WITH dates AS (
    -- we need this series so that days in the statistic
    -- that don't have any orders are included
    SELECT generate_series(
        CURRENT_DATE - INTERVAL '30 days',
        CURRENT_DATE - INTERVAL '1 day',
        '1 day'::interval
    )::date AS date_
),
order_stats AS (
    SELECT
        placed_at::date AS date_,
        SUM(CAST(orders.status != 'pending' AS INT)) AS counts,
        SUM(CAST((
            payments.refunded = TRUE AND
            payments.provider = 'card'
        ) AS INT)) AS refunds
    FROM orders
    INNER JOIN payments ON orders.id = payments.order_id
    WHERE placed_at >= CURRENT_DATE - INTERVAL '30 days'
        AND placed_at < CURRENT_DATE
    GROUP BY placed_at::date
)
SELECT
    dates.date_ AS "date!",
    COALESCE(rs.counts, 0) AS "counts!",
    COALESCE(rs.refunds, 0) AS "refunds!"
FROM dates
LEFT OUTER JOIN Order_stats AS rs ON dates.date_ = rs.date_
ORDER BY dates.date_;

-- name: order_states :many
-- expect: NN NN NN ⊤ ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO orders (user_id) VALUES (1)
-- witness_params: 'a'
SELECT
    orders.id AS "id",
    CASE
        WHEN orders.status = 'paid'::order_status THEN
            CASE
                WHEN COALESCE(
                    (
                        SELECT bool_and(payments.paid_at IS NOT NULL)
                        FROM payments
                        WHERE payments.order_id = orders.id
                    ),
                    TRUE
                ) = TRUE THEN 'paid'::order_status
                ELSE 'pending'::order_status
            END
        ELSE orders.status
    END AS "status!",
    COALESCE(orders.shipped_at, orders.placed_at) AS "last_change!",
    CASE
        WHEN orders.shipped_at IS NULL
            -- for old orders, shipped_at is empty.
            THEN NULL
        ELSE
            CASE
                -- for pending orders we show the duration until now
                WHEN orders.status = 'pending' THEN (CURRENT_TIMESTAMP - orders.placed_at)
                -- there are broken orders where the status is refunded and cancelled_at is NULL
                WHEN orders.cancelled_at IS NULL THEN NULL
                -- for the others we can show the full duration
                ELSE (orders.cancelled_at - orders.placed_at)
            END
    END AS "duration?",
    orders.note
FROM orders
INNER JOIN users ON orders.user_id = users.id
WHERE users.name = :name
ORDER BY orders.id DESC;
