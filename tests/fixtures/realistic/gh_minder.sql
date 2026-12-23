-- Real queries, from minder (a supply chain security service): https://github.com/mindersec/minder,
-- commit c4b50d737, folder database/query. Apache License 2.0, Copyright 2023 Stacklok, Inc.
-- Adapted: its tables and columns replaced by this database's, its structure kept.
-- `-- source:` is the file and the name of the original.

-- name: order_with_lines :many
-- source: profiles.sql GetProfileByProjectAndID
-- expect: NN NN ⊤ ⊤ NN ⊤ NN ⊤ ⊤[NN]
-- witness: INSERT INTO orders (id, user_id, total, note, shipped_at) VALUES (1, 2, 1, 'a', '2024-01-01'); INSERT INTO products (id, sku, name) VALUES (3, 'a', 'a'); INSERT INTO order_items (order_id, product_id, qty) VALUES (1, 3, 1)
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO orders (id, user_id, buyer_id) VALUES (2, 3, 1)
-- witness_params: 2, 1
-- witness_params: 3, 2
WITH helper AS (
    SELECT
        o.id AS order_id,
        ARRAY_AGG(ROW(i.product_id, i.price, ARRAY[o.note])::order_line) AS lines
    FROM orders o
    JOIN order_items i ON o.id = i.order_id
    WHERE o.user_id = :user_id
    GROUP BY o.id
)
SELECT o.*, helper.lines::order_line[] AS order_lines
FROM orders o
LEFT JOIN helper ON o.id = helper.order_id
WHERE o.user_id = :user_id AND o.id = :order_id;

-- name: users_with_badges :many
-- source: profiles.sql BulkGetProfilesByID
-- expect: NN NN ⊤ ⊤[NN]
WITH helper AS (
    SELECT
        u.id AS user_id,
        ARRAY_AGG(ROW(p.title, p.scores)::badge) AS badges
    FROM users u
    JOIN posts p ON u.id = p.author_id
    WHERE u.id = ANY(:user_ids::bigint[])
    GROUP BY u.id
)
SELECT u.id, u.name, u.email, helper.badges::badge[] AS badges
FROM users u
LEFT JOIN helper ON u.id = helper.user_id
WHERE u.id = ANY(:user_ids::bigint[]);

-- name: products_by_tags :many
-- source: profiles.sql ListProfilesByProjectIDAndLabel
-- expect: NN NN NN[⊤] ⊤[NN]
-- witness: INSERT INTO store.categories (id, name, slug) VALUES (1, 'c', 's'); INSERT INTO store.products (id, sku, title, price, category_id, tags) VALUES (1, 's', 't', 1, 1, '{a,NULL}'), (2, 'r', 't', 1, 1, '{}'); INSERT INTO store.reviews (product_id, rating) VALUES (1, 5)
-- witness_params: 1, '{*}', NULL
WITH helper AS (
    SELECT p.id AS product_id, ARRAY_AGG(r.rating) AS ratings
    FROM store.products p
    JOIN store.reviews r ON p.id = r.product_id
    WHERE p.category_id = :category_id
    GROUP BY p.id
)
SELECT p.id, p.title, p.tags, helper.ratings::int[] AS ratings
FROM store.products p
LEFT JOIN helper ON p.id = helper.product_id
WHERE p.category_id = :category_id
AND (
    -- the most common case first, if include_tags is empty, we list the products without tags
    -- we use coalesce to handle the case where include_tags is null
    (COALESCE(cardinality(:include_tags::TEXT[]), 0) = 0 AND p.tags = ARRAY[]::TEXT[]) OR
    -- if include_tags is equal to '*', we list all the products
    :include_tags::TEXT[] = ARRAY['*'] OR
    -- if include_tags is not empty and not a wildcard, we list the products that have them all
    (COALESCE(cardinality(:include_tags::TEXT[]), 0) > 0 AND p.tags @> :include_tags::TEXT[])
) AND (
    -- if exclude_tags is empty, we list all the products
    COALESCE(cardinality(:exclude_tags::TEXT[]), 0) = 0 OR
    -- if exclude_tags is not empty, we leave out the products with any of them
    NOT p.tags::TEXT[] && :exclude_tags::TEXT[]
);

-- name: titles_reviewed_by :many
-- source: profiles.sql ListProfilesInstantiatingRuleType
-- expect: NN
SELECT DISTINCT(p.title)
FROM store.products AS p
JOIN store.reviews AS r ON p.id = r.product_id
WHERE r.user_id = :user_id;

-- name: count_products_by_rating :many
-- source: profiles.sql CountProfilesByEntityType
-- expect: NN ⊤
SELECT COUNT(DISTINCT(p.id)) AS num_products, r.rating AS product_rating
FROM app.products AS p
JOIN app.reviews AS r ON p.id = r.product_id
GROUP BY r.rating;

-- name: count_categories_by_name :one
-- source: profiles.sql CountProfilesByName
-- expect: NN
SELECT COUNT(*) AS num_named_categories
FROM app.categories
WHERE lower(name) = lower(:name);

-- name: lock_category_by_name :one
-- source: profiles.sql GetProfileByNameAndLock
-- expect: NN ⊤ NN NN
SELECT *
FROM store.categories
WHERE lower(name) = lower(:name) AND slug = :slug
FOR UPDATE;

-- name: total_of_order :one
-- source: profile_status.sql GetProfileStatusByNameAndProject
-- expect: NN NN NN ⊤
-- witness: INSERT INTO orders (id, user_id, status) VALUES (1, 2, 'a'); INSERT INTO products (id, sku, name) VALUES (3, 'a', 'a'); INSERT INTO order_items (order_id, product_id, qty, price) VALUES (1, 3, 1, 1)
-- witness: INSERT INTO orders (id, user_id, status) VALUES (1, 2, 'a'); INSERT INTO products (id, sku, name) VALUES (3, 'a', 'a'); INSERT INTO order_items (order_id, product_id, qty) VALUES (1, 3, 1)
-- witness_params: 'a', 2
SELECT o.id, o.status, i.n, i.total
FROM (
    SELECT order_id, count(*) AS n, sum(price) AS total
    FROM order_items
    GROUP BY order_id
) i
INNER JOIN orders o ON o.id = i.order_id
WHERE lower(o.status) = lower(:status) AND o.user_id = :user_id;

-- name: oldest_order_dates :many
-- source: profile_status.sql ListOldestRuleEvaluationsByEntityID
-- expect: NN NN ⊤
-- witness: INSERT INTO store.users (id, email, name) VALUES (2, 'a@x', 'a'); INSERT INTO store.orders (id, user_id) VALUES (3, 2); INSERT INTO store.products (id, sku, title, price) VALUES (5, 'a', 'a', '10.00'); INSERT INTO store.order_items (order_id, product_id, qty, unit_price) VALUES (3, 5, 1, '1.00'); INSERT INTO store.payments (order_id, amount, provider) VALUES (3, '100.00', 'a')
-- witness_params: '{NULL,NULL,5}'
SELECT
    i.product_id,
    MIN(o.placed_at)::timestamptz AS oldest_placed_at,
    MIN(p.paid_at)::timestamptz AS oldest_paid_at
FROM store.order_items AS i
    INNER JOIN store.orders AS o ON i.order_id = o.id
    INNER JOIN store.payments AS p ON p.order_id = o.id
WHERE i.product_id = ANY (:product_ids::bigint[])
GROUP BY i.product_id;

-- name: order_lines_detail :many
-- source: profile_status.sql ListRuleEvaluationsByProfileId
-- expect: NN NN ⊤ NN ⊤ NN ⊤ NN NN ⊤ NN ⊤ NN NN ⊤
-- witness: INSERT INTO store.users (id, email, name, nickname) VALUES (1, 'a@x', 'a', 'n'); INSERT INTO store.addresses (id, user_id, line1, city, zip, country) VALUES (1, 1, 'l', 'c', 'z', 'fr'); INSERT INTO store.categories (id, name, slug) VALUES (1, 'c', 's'); INSERT INTO store.products (id, sku, title, price, category_id) VALUES (1, 's', 't', 1, 1); INSERT INTO store.orders (id, user_id, address_id, note) VALUES (1, 1, 1, 'n'); INSERT INTO store.order_items (order_id, product_id, qty, unit_price) VALUES (1, 1, 1, 1); INSERT INTO store.payments (order_id, amount, provider, paid_at, failure_reason) VALUES (1, 1, 'card', '2024-01-01', 'r')
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.addresses (id, user_id, line1, city, country) VALUES (1, 1, 'l', 'c', 'fr'); INSERT INTO store.products (id, sku, title, price) VALUES (1, 's', 't', 1); INSERT INTO store.orders (id, user_id, address_id) VALUES (1, 1, 1); INSERT INTO store.order_items (order_id, product_id, qty, unit_price) VALUES (1, 1, 1, 1); INSERT INTO store.payments (order_id, amount, provider) VALUES (1, 1, 'card')
-- witness_params: true, 1, NULL, NULL, NULL
-- witness_params: false, 1, NULL, NULL, NULL
WITH
    order_details AS (
        SELECT
            id,
            user_id,
            address_id,
            status AS order_status,
            note AS order_note,
            placed_at AS order_placed_at
        FROM store.orders
    ),
    payment_details AS (
        SELECT
            order_id,
            provider AS pay_provider,
            failure_reason AS pay_failure,
            amount AS pay_amount,
            paid_at AS pay_paid_at
        FROM store.payments
    )
SELECT
    od.order_status,
    od.order_placed_at,
    od.order_note,
    pd.pay_provider,
    pd.pay_failure,
    pd.pay_amount,
    pd.pay_paid_at,
    od.id AS order_id,
    u.name AS user_name,
    u.nickname AS user_nickname,
    a.city,
    a.zip,
    i.qty,
    pr.title AS product_title,
    c.name AS category
FROM store.order_items i
    INNER JOIN order_details od ON od.id = i.order_id
    INNER JOIN payment_details pd ON pd.order_id = i.order_id
    INNER JOIN store.users u ON u.id = od.user_id
    INNER JOIN store.addresses a ON a.id = od.address_id
    INNER JOIN store.products pr ON pr.id = i.product_id
    LEFT JOIN store.categories c ON c.id = pr.category_id AND :include_category::boolean
WHERE od.user_id = :user_id
    AND (pr.id = :product_id::bigint OR :product_id::bigint IS NULL)
    AND (a.city = :city OR :city IS NULL)
    AND (lower(pr.title) = lower(:title) OR :title IS NULL);

-- name: order_history_entry :one
-- source: eval_history.sql GetEvaluationHistory
-- expect: NN NN NN NN NN ⊤ ⊤ ⊤ ⊤
-- witness: INSERT INTO store.users (id, email, name, nickname) VALUES (1, 'a@x', 'a', 'n'); INSERT INTO store.addresses (id, user_id, line1, city, zip, country) VALUES (1, 1, 'l', 'c', 'z', 'fr'); INSERT INTO store.orders (id, user_id, address_id, note) VALUES (1, 1, 1, 'n'); INSERT INTO store.payments (order_id, amount, provider, failure_reason) VALUES (1, 1, 'card', 'r')
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.orders (id, user_id) VALUES (1, 1)
-- witness_params: 1, 1
SELECT
    o.id::bigint AS order_id,
    o.placed_at AS ordered_at,
    -- the buyer
    u.id AS user_id,
    u.name AS user_name,
    -- the order
    o.status AS order_status,
    o.note AS order_note,
    -- the payment
    p.provider AS payment_provider,
    p.failure_reason AS payment_failure,
    -- the address
    a.city AS address_city
FROM store.orders o
    JOIN store.users u ON o.user_id = u.id
    LEFT JOIN store.payments p ON p.order_id = o.id
    LEFT JOIN store.addresses a ON a.id = o.address_id
WHERE o.id = :order_id AND u.id = :user_id;

-- name: order_history :many
-- source: eval_history.sql ListEvaluationHistory
-- expect: NN NN NN NN NN ⊤ ⊤ ⊤
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.addresses (id, user_id, line1, city, country) VALUES (2, 1, 'a', 'a', 'b'); INSERT INTO store.orders (user_id) VALUES (1); INSERT INTO store.orders (user_id, address_id) VALUES (1, 2)
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.orders (id, user_id) VALUES (2, 1); INSERT INTO store.payments (order_id, amount, provider, failure_reason) VALUES (2, '100.00', 'a', 'a')
-- witness_params: true, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL
-- witness_params: NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL
SELECT
    o.id::bigint AS order_id,
    o.placed_at AS ordered_at,
    o.status,
    u.id AS user_id,
    u.name AS user_name,
    p.provider,
    p.failure_reason,
    a.city
FROM store.orders o
JOIN store.users u ON u.id = o.user_id
LEFT JOIN store.payments p ON p.order_id = o.id
LEFT JOIN store.addresses a ON a.id = o.address_id AND :include_address::boolean
-- cursor: rows strictly after (next, next_id) or before (prev, prev_id)
WHERE (:next::timestamptz IS NULL
       OR o.placed_at < :next
       OR (o.placed_at = :next AND o.id < :next_id::bigint))
  AND (:prev::timestamptz IS NULL
       OR o.placed_at > :prev
       OR (o.placed_at = :prev AND o.id > :prev_id::bigint))
  -- inclusion filters
  AND (:statuses::store.order_status[] IS NULL OR o.status = ANY(:statuses::store.order_status[]))
  AND (:names::text[] IS NULL OR u.name = ANY(:names::text[]))
  AND (:providers::text[] IS NULL OR p.provider = ANY(:providers::text[]))
  -- exclusion filters
  AND (:not_statuses::store.order_status[] IS NULL OR o.status != ALL(:not_statuses::store.order_status[]))
  AND (:not_providers::text[] IS NULL OR p.provider != ALL(:not_providers::text[]))
  -- time range filter
  AND (:from_ts::timestamptz IS NULL OR o.placed_at >= :from_ts)
  AND (:to_ts::timestamptz IS NULL OR o.placed_at < :to_ts)
ORDER BY
    CASE WHEN :next::timestamptz IS NULL THEN o.placed_at END ASC,
    CASE WHEN :prev::timestamptz IS NULL THEN o.placed_at END DESC,
    CASE WHEN :next::timestamptz IS NULL THEN o.id END ASC,
    CASE WHEN :prev::timestamptz IS NULL THEN o.id END DESC
LIMIT :size::bigint;

-- name: stale_orders :many
-- source: eval_history.sql ListEvaluationHistoryStaleRecords
-- expect: NN NN NN ⊤
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.users (id, email, name, nickname) VALUES (2, 'b@x', 'a', 'a'); INSERT INTO store.orders (user_id, placed_at) VALUES (1, '2024-01-01'), (2, '2024-01-01')
-- witness_params: '2024-02-01', NULL
SELECT o.placed_at, o.id, u.id AS user_id, u.nickname
FROM store.orders o
    JOIN store.users u ON o.user_id = u.id
    LEFT JOIN store.payments p
        ON p.order_id = o.id
        AND p.paid_at IS NOT NULL
WHERE o.placed_at < :threshold
    -- the following predicate ensures we get only the orders never paid
    AND p.order_id IS NULL
-- listing from oldest to newest
ORDER BY o.placed_at ASC, user_id ASC
LIMIT :size::integer;

-- name: users_with_comments :many
-- source: entities.sql GetEntitiesWithProps
-- expect: NN NN ⊤ NN
-- witness: INSERT INTO users (id, name) VALUES (2, 'a'); INSERT INTO posts (id, author_id, title) VALUES (3, 2, 'a'); INSERT INTO comments (post_id, author_id, content) VALUES (3, 2, 'a')
-- witness_params: NULL, 1, '{1,2}', NULL
-- note: json_object_agg raises on a NULL key, c.id without a comment: on every row returned it saw one key at least
SELECT
    u.id,
    u.name,
    p.display_name,
    JSON_OBJECT_AGG(
        c.id,
        c.content
    ) AS comments
FROM users u
    LEFT JOIN profiles p ON u.id = p.user_id
    LEFT JOIN comments c ON u.id = c.author_id
WHERE (u.age = :age OR :age IS NULL)
    AND u.id >= :cursor::bigint
    AND u.id = ANY(:user_ids::bigint[])
GROUP BY u.id, p.user_id
ORDER BY u.id
LIMIT :page_size::bigint;

-- name: order_exists_after :one
-- source: entities.sql EntityExistsAfterID
-- expect: NN
SELECT EXISTS (
    SELECT 1
    FROM app.orders
    WHERE app.orders.status = :status
        AND app.orders.id > :cursor
) AS exists;

-- name: child_categories :many
-- source: entities.sql ListEntitiesOriginatedFrom
-- expect: NN NN NN
SELECT *
FROM app.categories
WHERE parent_id = :parent_id::int
    AND (:name::text IS NULL OR name = :name)
ORDER BY name;

-- name: users_by_event_payload :many
-- source: entities.sql GetTypedEntitiesByProperty
-- expect: NN NN ⊤ NN ⊤ NN ⊤ ⊤ ⊤[⊤]
-- witness: INSERT INTO app.users (id, email, name, deleted_at, settings, tags) VALUES (1, 'a', 'a', '2024-01-01', '{}', '{t,NULL}'); INSERT INTO app.events (user_id, kind, payload, happened_at) VALUES (1, 'b', '{}', '2024-01-01')
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a'); INSERT INTO app.users (id, email, manager_id) VALUES (2, 'b', 1); INSERT INTO app.events (user_id, kind, payload, happened_at) VALUES (2, 'c', 'null', '2024-01-01')
-- witness_params: 0, 'b', '{}'
-- witness_params: 1, 'c', 'null'
SELECT u.*
FROM app.users u
    JOIN app.events e ON u.id = e.user_id
WHERE (:manager_id::bigint = 0::bigint OR u.manager_id = :manager_id)
    AND e.kind = :kind
    AND e.payload @> :value::jsonb;

-- name: orders_page :many
-- source: entities.sql GetEntitiesByTypePaginated
-- expect: NN NN NN ⊤ NN ⊤ NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a'); INSERT INTO app.orders (user_id, status, created_at, shipped_at, coupon) VALUES (1, '0', '2024-01-01', '2024-01-01', '0')
-- witness: INSERT INTO app.users (id, email) VALUES (2, 'a'); INSERT INTO app.orders (user_id, status, total, created_at, coupon) VALUES (2, '0', 1, '2024-01-01', '0')
-- witness_params: '0', 1, '{0}', 0, NULL
-- witness_params: '0', 2, '{0}', 0, NULL
SELECT *
FROM app.orders
WHERE app.orders.status = :status
    AND (:user_id::bigint = 0::bigint OR app.orders.user_id = :user_id)
    AND app.orders.coupon = ANY(:coupons::text[])
    AND (:cursor::bigint = 0::bigint OR app.orders.id > :cursor::bigint)
ORDER BY app.orders.id ASC
LIMIT :page_size;

-- name: root_categories :many
-- source: projects.sql ListAllRootProjects
-- expect: NN NUL NN NN
SELECT *
FROM store.categories
WHERE parent_id IS NULL;

-- name: parent_categories :many
-- source: projects.sql GetParentProjects
-- engine: bypass
-- expect: NN
WITH RECURSIVE get_parents AS (
    SELECT id, parent_id, name
    FROM store.categories
    WHERE store.categories.id = :id
    UNION
    (
        SELECT c.id, c.parent_id, c.name
        FROM store.categories c
        INNER JOIN get_parents gp ON c.id = gp.parent_id
        ORDER BY c.name ASC
    )
)
SELECT id
FROM get_parents;

-- name: upsert_profile :one
-- source: entities.sql UpsertProperty
-- engine: bypass
-- expect: NN ⊤ ⊤ NN
INSERT INTO profiles (
    user_id,
    display_name,
    settings
) VALUES (:user_id, :display_name, :settings::jsonb)
ON CONFLICT (user_id) DO UPDATE
SET
    display_name = :display_name,
    settings = :settings::jsonb
RETURNING *;

-- name: update_product :one
-- source: profiles.sql UpdateProfile
-- engine: bypass
-- expect: NN NN NN[⊤] ⊤
-- witness: INSERT INTO products (id, sku, name) VALUES (1, 'a', 'a')
-- witness_params: 'a', NULL, '{{NULL},{NULL}}', 1, 'a'
UPDATE products
SET
    title = :title,
    price = :price,
    tags = COALESCE(:tags::TEXT[], '{}'::TEXT[])
WHERE id = :id AND sku = :sku
RETURNING id, title, tags, price;
