-- search_path: app
-- Real queries, from zksync-era (a blockchain node): https://github.com/matter-labs/zksync-era,
-- commit 438a5e2fd, folder core/lib/dal/.sqlx (sqlx keeps each query of the code there). MIT
-- License (or Apache 2.0, at the user's choice), Copyright (c) 2019 Matter Labs. Adapted: its
-- tables and columns replaced by this database's (a batch is an order, a block one of its items,
-- a transaction's history the events), its structure kept. The queries have no name in the
-- original.

-- name: last_order_with_price :one
-- expect: NN
SELECT
    COALESCE(
        (
            SELECT
                MAX(product_id)
            FROM
                order_items
            WHERE
                order_id = (
                    SELECT
                        orders.id
                    FROM
                        orders
                    JOIN events ON orders.user_id = events.user_id
                    WHERE
                        state = 'paid'
                    ORDER BY
                        orders.id DESC
                    LIMIT
                        1
                )
        ),
        0
    ) AS "number!";

-- name: has_unsent_orders :one
-- expect: NN
SELECT
    EXISTS(
        SELECT
            1
        FROM
            orders
        WHERE
            id > 0
            AND status = :status
            AND user_id = :user_id
            AND (
                shipped_at IS NULL
                OR NOT EXISTS (
                    SELECT
                        1
                    FROM
                        events
                    WHERE
                        user_id = orders.user_id
                        AND state = 'shipped'
                )
            )
    ) AS "needs_shipping!";

-- name: count_same_payloads :one
-- expect: NN NN
SELECT
    COUNT(*) AS count_equal,
    (SELECT COUNT(*) FROM reviews) AS count_reviews
FROM events e
JOIN reviews r ON e.id = r.id
WHERE
    e.payload::text = r.body::text;

-- name: events_with_author :many
-- expect: NN NN NN NN NN
-- note: the WHERE reads users.is_admin: the LEFT JOIN's user is there on every row kept
SELECT
    e.id,
    e.user_id,
    e.kind,
    users.email,
    users.is_admin
FROM events e
LEFT JOIN users ON e.user_id = users.id
WHERE
    e.kind != 'finalized'
    AND users.is_admin = :is_admin
ORDER BY
    e.id ASC
LIMIT
    :num_limit;

-- name: items_of_batch :many
-- expect: NN NN ⊤
SELECT
    order_items.product_id,
    order_items.qty,
    order_items.note
FROM order_items
JOIN orders ON order_items.order_id = orders.id
WHERE orders.user_id = :user_id
ORDER BY product_id, qty DESC;

-- name: last_paid_order :one
-- expect: NN ⊤ NN
-- witness: INSERT INTO users (id, email) VALUES (1, 'a'); INSERT INTO events (user_id, kind, state, happened_at) VALUES (1, 'a', 'paid', '2024-01-01'); INSERT INTO orders (user_id, status, created_at) VALUES (1, 'a', '2024-01-01')
SELECT
    orders.id,
    events.day_txt,
    users.is_admin
FROM
    orders
INNER JOIN events ON orders.user_id = events.user_id
INNER JOIN users ON events.user_id = users.id
WHERE
    events.state = 'paid'
ORDER BY
    orders.id DESC
LIMIT
    1;

-- name: product_of_last_line :one
-- expect: NN NN
SELECT
    title,
    list_price
FROM
    (
        SELECT
            product_id
        FROM
            order_items
        WHERE
            order_items.order_id = :order_id
            AND order_items.qty <= :max_qty
        ORDER BY
            order_items.qty DESC,
            order_items.product_id DESC
        LIMIT
            1
    ) last_line
JOIN products ON product_id = products.id
WHERE
    product_id != :excluded_id;

-- name: orders_ready_for_review :many
-- expect: NN NN NN ⊤
SELECT
    orders.id,
    orders.total,
    orders.shipped_at,
    orders.coupon
FROM
    orders
LEFT JOIN reviews ON reviews.user_id = orders.user_id
WHERE
    orders.id != 0
    AND reviews.id IS NULL
    AND orders.total IS NOT NULL
    AND orders.shipped_at IS NOT NULL
ORDER BY
    orders.id
LIMIT
    :num_limit;

-- name: users_of_orders :many
-- expect: NN ⊤ ⊤
SELECT
    users.id,
    users.manager_id,
    events.kind
FROM
    users
INNER JOIN orders
    ON
        users.id = orders.user_id
        OR users.manager_id = orders.user_id
LEFT JOIN events
    ON
        users.id = events.user_id
WHERE
    orders.status != 'finalized'
ORDER BY
    orders.id ASC
LIMIT
    1;

-- name: orders_after_last_paid :many
-- expect: NN NN NN ⊤ NN ⊤ ⊤
-- witness: INSERT INTO users (id, email) VALUES (1, 'a'); INSERT INTO orders (user_id, status, created_at) VALUES (1, 'a', '2024-01-01')
-- witness_params: 1, NULL
SELECT
    *
FROM
    orders
WHERE
    user_id = :user_id
    AND id > COALESCE(
        (
            SELECT
                events.id
            FROM
                events
            JOIN users ON users.id = events.user_id
            WHERE
                events.score IS NOT NULL
                AND users.id = :user_id
                AND events.state = 'paid'
            ORDER BY
                events.id DESC
            LIMIT
                1
        ),
        0
    )
ORDER BY
    id
LIMIT
    :num_limit;

-- name: last_shipped_before :one
-- expect: ⊤
-- witness: INSERT INTO users (id, email) VALUES (1, 'a'); INSERT INTO events (user_id, kind, happened_at) VALUES (1, 'a', '2024-01-01'); INSERT INTO orders (user_id, status, created_at, shipped_at) VALUES (1, 'a', '2024-01-01', '2024-01-01')
-- witness_params: 2000000000
SELECT
    MAX(orders.id)
FROM
    orders
JOIN users ON (orders.user_id = users.id)
JOIN events AS shipping ON (users.id = shipping.user_id)
WHERE
    shipping.happened_at IS NOT NULL
    AND orders.shipped_at IS NOT NULL
    AND orders.coupon IS NULL
    AND EXTRACT(
        EPOCH
        FROM
        shipping.happened_at
    ) < :before;

-- name: last_ready_order :one
-- expect: ⊤
-- note: both sides are aggregates, one row each; LEAST ignores a NULL, and is NULL when both are:
-- no order, and a NULL :default_id
WITH available_orders AS (
    SELECT
        MAX(id) AS "last_order"
    FROM
        orders
    WHERE
        shipped_at IS NOT NULL
),
processed_orders AS (
    SELECT
        COALESCE(MAX(order_id), :default_id::bigint) + :window_size::bigint AS "last_ready_order"
    FROM
        order_items
    WHERE
        note IS NOT NULL
)
SELECT
    LEAST(last_order, last_ready_order) AS "last_ready_order"
FROM
    available_orders
FULL JOIN processed_orders ON TRUE;

-- name: count_unreviewed_products :one
-- expect: NN
SELECT
    COUNT(*) AS "count!"
FROM
    products p
LEFT JOIN
    reviews r
    ON
        p.id = r.product_id
WHERE
    p.id >= :min_id
    AND p.price IS NOT NULL
    AND p.stock IS NOT NULL
    AND (
        r.product_id IS NULL
        OR (r.rating = :rating AND r.user_id < :max_user_id)
    );

-- name: latest_items_of_orders :many
-- expect: NN NN NN
SELECT
    o.id,
    lat.product_id,
    lat.qty
FROM
    orders o
JOIN LATERAL (
    SELECT
        product_id,
        qty
    FROM
        order_items
    WHERE
        order_id = o.id
        AND product_id <= :max_product_id
        AND
        product_id <= COALESCE(
            (
                SELECT
                    MAX(id)
                FROM
                    products
            ),
            (
                SELECT
                    id
                FROM
                    users
                LIMIT 1
            )
        )
    ORDER BY
        product_id DESC,
        qty DESC
    LIMIT
        1
) lat ON TRUE
WHERE
    id = ANY(:order_ids);

-- name: items_of_open_orders :many
-- expect: ⊤ NN ⊤ NN NN
-- witness: INSERT INTO users (id, email) VALUES (1, 'a'); INSERT INTO orders (id, user_id, status, total, created_at, coupon) VALUES (1, 1, 'a', 1, '2024-01-01', 'b'); INSERT INTO products (id, sku, title) VALUES (2, 'a', 'a'); INSERT INTO order_items (order_id, product_id, qty, unit_price) VALUES (1, 2, 1, 1)
-- witness_params: 'b'
SELECT
    orders.coupon,
    order_items.product_id,
    order_items.note,
    order_id AS "order_id!",
    orders.created_at
FROM
    orders
JOIN order_items ON orders.id = order_items.order_id
WHERE
    (
        orders.coupon IS NULL
        OR orders.coupon = :coupon
    )
    AND orders.total IS NOT NULL
    AND orders.shipped_at IS NULL
ORDER BY
    order_id,
    product_id;

-- name: first_order_in_ranges :many
-- expect: ⊤ ⊤ ⊤
WITH
sl AS (
    SELECT
        (
            SELECT
                ARRAY[id, user_id] AS kv
            FROM
                orders
            WHERE
                orders.id >= u.start_id
                AND orders.id <= u.end_id
            ORDER BY
                orders.id
            LIMIT
                1
        )
    FROM
        UNNEST(:start_ids::bigint [], :end_ids::bigint []) AS u (start_id, end_id)
)
SELECT
    sl.kv[1] AS "order_id?",
    sl.kv[2] AS "user_id?",
    users.email
FROM
    sl
LEFT OUTER JOIN users ON users.id = sl.kv[2];

-- name: last_number :one
-- expect: NN
SELECT
    GREATEST(
        (
            SELECT
                MAX(order_items.product_id)
            FROM
                order_items
            JOIN products ON order_items.product_id = products.id
            WHERE
                products.discontinued_at IS NULL
        ),
        (
            SELECT
                MAX(product_id)
            FROM
                reviews
            WHERE
                user_id = (
                    SELECT
                        user_id
                    FROM
                        events
                    WHERE
                        state = 'paid'
                    ORDER BY
                        id DESC
                    LIMIT
                        1
                )
        ),
        0
    ) AS "number!";

-- name: payload_of_last_event :one
-- expect: NN NN ⊤ ⊤
-- witness: INSERT INTO events (user_id, kind, payload, state, happened_at) VALUES (1, 'a', '{"calldata": "x"}', 'new', '2024-01-01'); INSERT INTO products (id, sku, title) VALUES (1, 'a', 'a')
-- witness: INSERT INTO events (user_id, kind, state, happened_at) VALUES (1, 'a', 'new', '2024-01-01'); INSERT INTO products (id, sku, title) VALUES (1, 'a', 'a'); INSERT INTO reviews (product_id, body) VALUES (1, 'a')
-- witness_params: 'a'
SELECT
    products.id,
    products.title,
    reviews.body AS "review_body?",
    e.payload -> 'calldata' AS "calldata?"
FROM
    (
        SELECT
            id,
            user_id,
            payload,
            score
        FROM
            events
        WHERE
            kind = :kind
            AND state = 'new'
        ORDER BY
            happened_at DESC,
            id DESC
        LIMIT
            1
    ) e
JOIN products ON products.id = e.user_id
LEFT JOIN reviews ON reviews.product_id = products.id
WHERE
    e.id <= (
        SELECT
            MAX(id)
        FROM
            events
    );

-- name: soft_and_hard :one
-- expect: ⊤ ⊤ ⊤ ⊤ ⊤
-- witness: INSERT INTO events (user_id, kind, happened_at) VALUES (1, 'soft', '2024-01-01')
-- witness: INSERT INTO events (user_id, kind, payload, happened_at) VALUES (1, 'hard', '{}', '2024-01-01')
WITH
soft AS (
    SELECT
        id,
        user_id
    FROM
        events
    WHERE
        kind = 'soft'
    ORDER BY
        id DESC
    LIMIT
        1
),
hard AS (
    SELECT
        id,
        user_id,
        payload
    FROM
        events
    WHERE
        kind = 'hard'
    ORDER BY
        id DESC
    LIMIT
        1
)
SELECT
    soft.id AS last_soft_id,
    soft.user_id AS last_soft_user_id,
    hard.id AS last_hard_id,
    hard.user_id AS last_hard_user_id,
    hard.payload AS last_hard_payload
FROM
    soft
FULL JOIN hard ON TRUE;

-- name: orders_and_previous :many
-- expect: NN NN ⊤ ⊤ ⊤ ⊤
SELECT
    orders.id AS "order_id",
    orders.created_at AS "created_at",
    previous.status AS "previous_status?",
    orders.total AS "total",
    order_items.qty AS "qty?",
    order_items.note AS "note?"
FROM
    orders
LEFT JOIN orders previous
    ON previous.id = orders.id - 1
LEFT JOIN order_items
    ON order_items.order_id = orders.id
WHERE
    orders.id > :min_id
ORDER BY
    orders.id ASC,
    order_items.product_id ASC;

-- name: latest_line_of_products :many
-- expect: NN NN NN NN NN
-- witness: INSERT INTO users (id, email) VALUES (1, 'a'); INSERT INTO orders (id, user_id, status, created_at) VALUES (1, 1, 'a', '2024-01-01'); INSERT INTO products (id, sku, title) VALUES (1, 'a', 'a'); INSERT INTO order_items (order_id, product_id, qty, unit_price) VALUES (1, 1, 1, 1)
-- witness_params: 1, 1, 1, 1
-- note: MAX of arrays compares them element by element: op[1] and op[2] are the last order and its quantity
SELECT
    order_items.product_id AS "product_id!",
    order_items.unit_price AS "unit_price!",
    order_items.order_id AS "order_id!",
    products.title AS "title!",
    products.list_price
FROM
    (
        SELECT
            product_id,
            MAX(ARRAY[order_id, qty]::BIGINT []) AS op
        FROM
            order_items
        WHERE
            order_id <= :max_order_id
            AND product_id >= :min_product_id
            AND product_id <= :max_product_id
        GROUP BY
            product_id
        ORDER BY
            product_id
    ) AS keys
INNER JOIN order_items
    ON
        keys.product_id = order_items.product_id
        AND order_items.order_id = keys.op[1]
        AND order_items.qty = keys.op[2]
INNER JOIN products ON keys.product_id = products.id
WHERE
    products.list_price <= :max_price;

-- name: last_two_items_of_orders :many
-- expect: NN ⊤ NN NN
SELECT
    orders.id AS order_id,
    lines.note,
    lines.title AS "title!",
    lines.product_id AS product_id
FROM
    orders
JOIN LATERAL (
    SELECT
        note,
        title,
        product_id
    FROM order_items
    LEFT JOIN products
        ON products.id = order_items.product_id
    WHERE
        order_items.order_id = orders.id
        AND
        (
            products.category != 'pending'
            OR note IS NULL
        )
    ORDER BY product_id DESC
    LIMIT 2
) lines ON TRUE
WHERE
    orders.id > 0
    AND orders.shipped_at IS NULL
    AND orders.coupon IS NULL
    AND lines.title IS NOT NULL
ORDER BY orders.id, lines.product_id DESC;

-- name: events_details :many
-- expect: NN ⊤ ⊤ NN NN ⊤ ⊤ ⊤
-- witness: INSERT INTO users (id, email, name) VALUES (1, 'a', 'n'), (2, 'b', NULL); INSERT INTO events (id, user_id, kind, happened_at, payload, amount_txt, score) VALUES (1, 1, 'k', '2024-01-01', '{"to": 1, "contractAddress": "x"}', '1', 1), (2, 2, 'k', '2024-01-01', '{"a": 1}', NULL, NULL)
-- witness_params: '{1,2}'
SELECT
    events.id AS event_id,
    events.amount_txt,
    events.score,
    events.user_id AS "user_id!",
    events.kind,
    events.payload -> 'to' AS "transfer_to?",
    events.payload -> 'contractAddress' AS "address?",
    users.name
FROM
    events
JOIN users ON users.id = events.user_id
WHERE
    events.id = ANY(:event_ids)
    AND events.payload != '{}'::jsonb;

-- name: latest_prices :many
-- expect: ⊤ NN ⊤
WITH latest_products AS (
    SELECT DISTINCT ON (sku)
        sku,
        category,
        title,
        price
    FROM products
    ORDER BY sku, discontinued_at DESC, id DESC
)
SELECT lp.category, lp.title, lp.price
FROM categories c
JOIN latest_products lp ON c.name = lp.sku
WHERE
    lp.title <> ''
    AND (
        lp.category <> 'internal'
        OR lp.category IS NULL
    );

-- name: order_with_batch :many
-- expect: NN NN NN ⊤ NN ⊤
-- witness: INSERT INTO users (id, email) VALUES (1, 'a'); INSERT INTO orders (id, user_id, status, created_at) VALUES (1, 1, 'a', '2024-01-01'); INSERT INTO products (id, sku, title) VALUES (2, 'a', 'a'); INSERT INTO order_items (order_id, product_id, qty, unit_price) VALUES (1, 2, 1, 1)
-- witness_params: 2, 1, 2
-- note: batch has one row, joined on true; the join on orders.id = batch.id keeps an id that is set
WITH batch AS (
    SELECT
        COALESCE(
            (
                SELECT
                    order_items.order_id
                FROM
                    order_items
                WHERE
                    product_id = :product_id
                LIMIT 1
            ),
            (
                SELECT
                    (MAX(id) + 1)
                FROM
                    orders
                WHERE
                    shipped_at IS NOT NULL
            ),
            (
                SELECT
                    MAX(id) + 1
                FROM
                    users
            )
        ) AS id
)
SELECT
    products.id,
    batch.id AS "batch_id!",
    (products.list_price + orders.user_id) AS "score!",
    products.category,
    orders.status,
    orders.coupon
FROM
    products
INNER JOIN batch ON true
INNER JOIN orders ON orders.id = batch.id
WHERE
    products.id BETWEEN :min_id AND :max_id;
