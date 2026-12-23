-- Real queries, from hatchet (a task and workflow engine): https://github.com/hatchet-dev/hatchet,
-- commit 39167a2d2, folder pkg/repository/sqlcv1. MIT License, Copyright (c) 2023-present Hatchet
-- Technologies Inc. Adapted: its tables and columns replaced by this database's, its structure kept.
-- `-- source:` is the file and the name of the original.

-- name: stock_and_sales :many
-- source: allocated_resources.sql CountAllocatedResourcesByTenant
-- expect: NN NN NN
-- note: a product never sold or without stock sums NULLs only: GREATEST(NULL, 0) is 0
WITH counts AS (
    SELECT product_id, qty AS sold, NULL::int AS stock
    FROM app.order_items
    WHERE :product_ids::bigint[] IS NULL OR product_id = ANY(:product_ids::bigint[])
    UNION ALL
    SELECT id, 0, stock
    FROM app.products
    WHERE :product_ids::bigint[] IS NULL OR id = ANY(:product_ids::bigint[])
)
SELECT
    product_id,
    GREATEST(SUM(sold), 0)::bigint AS sold,
    GREATEST(SUM(stock), 0)::bigint AS stock
FROM counts
GROUP BY product_id
HAVING SUM(sold) > 0 OR SUM(stock) > 0
ORDER BY product_id;

-- name: order_counts_by_category :many
-- source: concurrency.sql GetWorkflowConcurrencyQueueCounts
-- expect: NN NN NN
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.categories (id, name, slug) VALUES (1, 'a', 'a'); INSERT INTO store.orders (id, user_id) VALUES (3, 1); INSERT INTO store.products (id, sku, title, price, category_id, active) VALUES (2, 'a', 'a', '100.00', 1, false); INSERT INTO store.order_items (order_id, product_id, qty, unit_price) VALUES (3, 2, 1, '100.00')
-- witness_params: 1
SELECT c.name AS category, o.status, COUNT(*) AS n
FROM store.order_items i
JOIN store.orders o ON o.id = i.order_id
JOIN store.products p ON p.id = i.product_id
JOIN store.categories c ON c.id = p.category_id
WHERE o.user_id = :user_id::bigint AND p.active = FALSE
GROUP BY c.name, o.status;

-- name: is_category_active :one
-- source: concurrency.sql CheckTenantStrategyActive
-- expect: NN
SELECT (
    EXISTS (
        SELECT 1
        FROM store.products p
        WHERE p.category_id = :category_id::bigint AND p.active
    )
    OR EXISTS (
        SELECT 1
        FROM (
            SELECT DISTINCT p.category_id
            FROM store.products p
            WHERE p.category_id = :category_id::bigint
        ) w
        JOIN LATERAL (
            SELECT o.id
            FROM store.orders o
            JOIN store.order_items i ON i.order_id = o.id
            JOIN store.products p ON p.id = i.product_id
            WHERE p.category_id = w.category_id AND o.cancelled_at IS NULL
            ORDER BY o.placed_at DESC
            LIMIT 1
        ) latest ON TRUE
        JOIN LATERAL (
            SELECT 1
            FROM store.payments pay
            WHERE pay.order_id = latest.id AND pay.paid_at IS NULL
            LIMIT 1
        ) hit ON TRUE
    )
)::bool AS is_active;

-- name: payments_of_latest_orders :many
-- source: concurrency.sql ListWorkflowConcurrencyStrategiesForTenant
-- expect: NN NN NN NN ⊤ NN ⊤
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.orders (id, user_id) VALUES (2, 1); INSERT INTO store.payments (order_id, amount, provider, paid_at) VALUES (2, '1.50', 'a', '2024-01-01')
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.orders (id, user_id, coupon_code) VALUES (2, 1, 'a'); INSERT INTO store.payments (order_id, amount, provider) VALUES (2, '1.00', 'a')
WITH latest AS (
    SELECT DISTINCT ON (o.user_id) o.user_id, o.id AS order_id
    FROM store.orders o
    JOIN store.users u ON u.id = o.user_id
    WHERE u.deleted_at IS NULL AND o.cancelled_at IS NULL
    ORDER BY o.user_id, o.placed_at DESC
)
SELECT
    p.id, p.order_id, p.amount, p.provider, p.paid_at,
    u.name AS user_name,
    o.coupon_code
FROM latest l
JOIN store.payments p ON p.order_id = l.order_id
JOIN store.orders o ON o.id = p.order_id
JOIN store.users u ON u.id = o.user_id
WHERE NOT p.refunded
ORDER BY p.id;

-- name: labels_of_reviewed_products :many
-- source: concurrency.sql ListTenantConcurrencyStrategyUsage
-- expect: NN NN NN NN
WITH latest AS (
    SELECT DISTINCT ON (r.product_id) r.product_id, r.id AS review_id
    FROM app.reviews r
    WHERE r.user_id = :user_id::bigint AND r.rating IS NOT NULL
    ORDER BY r.product_id, r.created_at DESC
)
SELECT
    p.category_id::BIGINT AS category_id,
    l.product_id,
    p.title,
    (CASE WHEN p.discontinued THEN p.sku ELSE c.name END)::TEXT AS label
FROM latest l
JOIN app.products p ON p.id = l.product_id
JOIN app.categories c ON c.id = p.category_id
WHERE p.category_id IS NOT NULL
ORDER BY p.category_id, p.title, label;

-- name: notification_types :many
-- source: concurrency.sql ListConcurrencyKeys
-- expect: NN NN NN ⊤ NN
-- witness: INSERT INTO user_account (id, username, email, hashed_password) VALUES ('00000000-0000-0000-0000-000000000001', 'a', 'a', ''); INSERT INTO notification (type, read, sender_id, receiver_id) VALUES ('a', true, '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001')
-- witness_params: '00000000-0000-0000-0000-000000000001', NULL, NULL, false, NULL, NULL
-- note: the array of a group's ids has at least one, the first is never NULL
WITH keys AS (
    SELECT
        type,
        (COUNT(*) FILTER (WHERE read))::BIGINT AS read_count,
        (COUNT(*) FILTER (WHERE NOT read))::BIGINT AS unread_count,
        (MIN(created_at) FILTER (WHERE NOT read))::TIMESTAMPTZ AS oldest_unread_at,
        (ARRAY_AGG(id ORDER BY id DESC))[1] AS latest_id
    FROM notification
    WHERE receiver_id = :receiver_id::uuid
        AND (:search::TEXT IS NULL OR strpos(lower(type), lower(:search::TEXT)) > 0)
    GROUP BY type
)
SELECT
    type,
    read_count,
    unread_count,
    oldest_unread_at,
    COALESCE(latest_id, :default_id::INTEGER)::INTEGER AS latest_id
FROM keys
WHERE NOT :only_unread::BOOLEAN OR unread_count > 0
ORDER BY unread_count DESC, oldest_unread_at ASC NULLS LAST, type ASC
OFFSET :skip::BIGINT
LIMIT :page_size::BIGINT;

-- name: category_activity :many
-- source: concurrency.sql ListWorkflowConcurrencyKeys
-- expect: ⊤ NN NN ⊤
-- witness: INSERT INTO store.products (id, sku, title, price, active) VALUES (1, 'a', 'a', '0.00', false); INSERT INTO store.reviews (product_id, rating) VALUES (1, 1)
-- witness_params: '{1}', NULL, NULL, NULL, NULL
WITH keys AS (
    SELECT
        p.category_id,
        (COUNT(*) FILTER (WHERE p.active))::BIGINT AS active_count,
        (COUNT(*) FILTER (WHERE NOT p.active))::BIGINT AS inactive_count,
        MIN(r.created_at)::TIMESTAMPTZ AS first_review_at
    FROM store.products p
    LEFT JOIN store.reviews r
        ON NOT p.active
        AND r.product_id = p.id
        AND r.rating = ANY(:ratings::int[])
    WHERE :search::TEXT IS NULL OR strpos(lower(p.title), lower(:search::TEXT)) > 0
    GROUP BY p.category_id
)
SELECT *
FROM keys
WHERE NOT :only_inactive::BOOLEAN OR inactive_count > 0
ORDER BY inactive_count DESC, first_review_at ASC NULLS LAST, category_id ASC
OFFSET :skip::BIGINT
LIMIT :page_size::BIGINT;

-- name: count_notification_types :one
-- source: concurrency.sql CountConcurrencyKeys
-- expect: NN
SELECT COUNT(*)::BIGINT AS n
FROM (
    SELECT type
    FROM notification
    WHERE receiver_id = :receiver_id::uuid
        AND (:search::TEXT IS NULL OR strpos(lower(type), lower(:search::TEXT)) > 0)
    GROUP BY type
    HAVING NOT :only_unread::BOOLEAN OR COUNT(*) FILTER (WHERE NOT read) > 0
) k;

-- name: has_new_member :one
-- source: dispatcher.sql HasDispatcherHeartbeatingThroughout
-- expect: NN
SELECT EXISTS (
    SELECT 1
    FROM user_account
    WHERE is_active = true
        AND joined_at > NOW() - INTERVAL '15 seconds'
) AS has_new_member;

-- name: addresses_for_pairs :many
-- source: filters.sql ListFiltersForEventTriggers
-- expect: NN NN NN ⊤ NN NN NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a'); INSERT INTO app.addresses (user_id, city, zip, country) VALUES (1, 'Paris', NULL, 'FR'), (1, 'Paris', '75001', 'FR')
-- witness_params: '{1}', '{Paris}', 'FR', NULL, NULL
-- note: (user_id, city) = (...) keeps a city that is set
WITH inputs AS (
    SELECT DISTINCT
        UNNEST(:user_ids::BIGINT[]) AS user_id,
        UNNEST(:cities::TEXT[]) AS city
)
SELECT a.*
FROM app.addresses a
JOIN inputs i ON (a.user_id, a.city) = (i.user_id, i.city)
WHERE a.country = :country::TEXT
ORDER BY a.id DESC
LIMIT COALESCE(:page_size::BIGINT, 20000)
OFFSET COALESCE(:skip::BIGINT, 0);

-- name: products_filtered :many
-- source: filters.sql ListFilters
-- expect: NN NN NN ⊤ NN ⊤ NN ⊤ NN ⊤ NN[⊤] ⊤
-- witness: INSERT INTO store.products (sku, title, price, released_on, tags) VALUES ('a', 'a', '1.50', '2024-01-01', '{a,NULL}')
-- witness: INSERT INTO store.products (sku, title, price) VALUES ('a', 'a', '2.00')
SELECT *
FROM store.products
WHERE active
    AND (:category_ids::BIGINT[] IS NULL OR category_id = ANY(:category_ids::BIGINT[]))
    AND (:skus::TEXT[] IS NULL OR sku = ANY(:skus::TEXT[]))
ORDER BY id DESC
LIMIT :page_size::BIGINT
OFFSET :skip::BIGINT;

-- name: count_products_filtered :one
-- source: filters.sql CountFilters
-- expect: NN
WITH filtered AS (
    SELECT *
    FROM store.products
    WHERE active
        AND (:category_ids::BIGINT[] IS NULL OR category_id = ANY(:category_ids::BIGINT[]))
        AND (:skus::TEXT[] IS NULL OR sku = ANY(:skus::TEXT[]))
    ORDER BY id DESC
    LIMIT 20000
)
SELECT COUNT(*)
FROM filtered;

-- name: shipped_units_by_user :many
-- source: lease.sql ListActiveWorkers
-- expect: NN ⊤ NN NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a'); INSERT INTO app.orders (id, user_id, status, created_at, shipped_at) VALUES (2, 1, 'a', now(), '2024-01-01'); INSERT INTO app.products (id, sku, title) VALUES (3, 'a', 'a'); INSERT INTO app.order_items (order_id, product_id, qty, unit_price) VALUES (2, 3, 1, 1)
SELECT
    u.id,
    u.name,
    EXISTS (
        SELECT 1
        FROM app.reviews r
        WHERE r.user_id = u.id AND r.rating IN (4, 5)
    ) AS is_fan,
    o.status,
    SUM(i.qty)::int AS units
FROM app.users u
JOIN app.orders o ON o.user_id = u.id
JOIN app.order_items i ON i.order_id = o.id
WHERE u.deleted_at IS NULL
    AND o.shipped_at IS NOT NULL
    AND o.created_at > NOW() - INTERVAL '30 days'
    AND u.is_admin = false
GROUP BY u.id, u.name, o.status;

-- name: own_comments_on_posts :many
-- source: olap.sql ListTasksByDAGIds
-- expect: NN NN NN ⊤ NN NN NN
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO posts (id, author_id, title, published_at) VALUES (1, 1, 't', '2024-01-01'); INSERT INTO comments (id, post_id, author_id, parent_id, content) VALUES (1, 1, 1, NULL, 'c'), (2, 1, 1, 1, 'd')
-- witness_params: '{1}', 1
WITH lookups AS MATERIALIZED (
    SELECT id, author_id, published_at
    FROM posts
    WHERE id = ANY(:post_ids::int[]) AND author_id = :author_id::bigint
)
SELECT DISTINCT ON (c.id)
    c.*,
    lt.author_id AS post_author_id
FROM lookups lt
JOIN comments c ON (c.post_id, c.author_id) = (lt.id, lt.author_id)
JOIN users u ON u.id = c.author_id
WHERE c.created_at >= (SELECT MIN(published_at) FROM lookups)
ORDER BY c.id, c.created_at DESC;

-- name: complete_from :one
-- source: olap.sql GetOLAPAggregatesCompleteFrom
-- expect: NN
SELECT COALESCE(
    DATE_BIN('1 minute', MIN(placed_at)::TIMESTAMPTZ, TIMESTAMPTZ '1970-01-01 00:00:00+00') + INTERVAL '1 day',
    TIMESTAMPTZ '1970-01-01 00:00:00+00'
)::TIMESTAMPTZ AS complete_from
FROM store.orders
WHERE user_id = :user_id AND shipped_at IS NOT NULL;

-- name: comments_and_replies :many
-- source: olap.sql FlattenTasksByExternalIds
-- expect: NN NN NN ⊤ NN
WITH lookups AS MATERIALIZED (
    SELECT *
    FROM comments
    WHERE id = ANY(:comment_ids::bigint[])
), replies AS (
    SELECT l.post_id, c.id AS comment_id, c.created_at
    FROM lookups l
    JOIN comments c ON l.id = c.parent_id AND l.post_id = c.post_id
    WHERE l.author_id IS NOT NULL
        AND c.created_at >= (SELECT MIN(created_at) FROM lookups WHERE author_id IS NOT NULL)
), unioned AS (
    SELECT l.post_id AS post_id, l.id AS comment_id, l.created_at AS created_at
    FROM lookups l
    UNION ALL
    SELECT r.post_id AS post_id, r.comment_id AS comment_id, r.created_at AS created_at
    FROM replies r
)
SELECT c.post_id, c.id, c.created_at, c.author_id, c.content AS body
FROM comments c
JOIN unioned un ON (c.created_at, c.id) = (un.created_at, un.comment_id);

-- name: review_display_names :many
-- source: olap.sql ListWorkflowRunDisplayNames
-- expect: NN ⊤ ⊤
SELECT
    r.id,
    COALESCE(p.title, u.name) AS display_name,
    COALESCE(p.released_on::timestamptz, u.created_at) AS since
FROM store.reviews r
LEFT JOIN store.users u ON (r.user_id, r.rating) = (u.id, 5)
LEFT JOIN store.products p ON (r.product_id, r.rating) = (p.id, 1)
WHERE r.id = ANY(:review_ids::bigint[])
LIMIT 10000;

-- name: product_order_stats :many
-- source: olap.sql PopulateEventData
-- expect: NN NN NN NN NN
-- note: o.id is a primary key, inner joined: the FILTER keeps every row of a group, which has one
SELECT
    p.id,
    COUNT(*) FILTER (WHERE o.status = 'pending') AS pending_count,
    COUNT(*) FILTER (WHERE o.status = 'paid') AS paid_count,
    COUNT(*) FILTER (WHERE o.status = 'cancelled') AS cancelled_count,
    JSON_AGG(JSON_BUILD_OBJECT('order_id', o.id, 'note', o.note)) FILTER (WHERE o.id IS NOT NULL)::JSONB AS orders
FROM store.products p
JOIN store.order_items i ON i.product_id = p.id
JOIN store.orders o ON o.id = i.order_id
WHERE p.id = ANY(:product_ids::bigint[])
    AND o.placed_at >= :since::timestamptz
GROUP BY p.id;

-- name: order_durations :many
-- source: olap.sql GetDagDurations
-- expect: NN ⊤ ⊤
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a'), (2, 'b'); INSERT INTO app.orders (id, user_id, status, created_at) VALUES (1, 1, 'new', '2024-01-01'), (2, 2, 'new', '2024-01-01'); INSERT INTO app.events (user_id, kind, happened_at) VALUES (1, 'started', '2024-01-01'), (1, 'completed', '2024-01-02'), (2, 'viewed', '2024-01-01')
-- witness_params: '{1,2}', '2024-01-01'
SELECT
    o.id,
    MIN(e.happened_at) FILTER (WHERE e.kind = 'started')::TIMESTAMPTZ AS started_at,
    MAX(e.happened_at) FILTER (WHERE e.kind IN ('completed', 'failed', 'cancelled'))::TIMESTAMPTZ AS finished_at
FROM app.orders o
JOIN app.events e ON e.user_id = o.user_id
WHERE o.id = ANY(:order_ids::bigint[])
    AND o.created_at >= :since::TIMESTAMPTZ
    AND e.happened_at >= :since::TIMESTAMPTZ
GROUP BY o.id;

-- name: first_events :many
-- source: olap.sql GetTaskStartedTimestamps
-- expect: NN NN NN
-- note: (user_id, kind) IN (...) keeps a user_id that is set
SELECT
    user_id,
    kind,
    MIN(happened_at)::timestamptz AS started_at
FROM app.events
WHERE (user_id, kind) IN (
        SELECT UNNEST(:user_ids::bigint[]), UNNEST(:kinds::text[])
    )
    AND happened_at >= :since::timestamptz
GROUP BY user_id, kind;

-- name: events_with_metadata :many
-- source: olap.sql ListWorkflowRunExternalIds
-- expect: NN
-- witness: INSERT INTO app.events (kind, happened_at, state, payload) VALUES ('k', '2024-01-02', 'new', '{"env": "prod"}')
-- witness_params: '2024-01-01', NULL, '{new}', '{env}', '{prod}', NULL
SELECT id
FROM app.events
WHERE happened_at > :since::TIMESTAMPTZ
    AND (:until::TIMESTAMPTZ IS NULL OR happened_at <= :until::TIMESTAMPTZ)
    AND state = ANY(CAST(:states::TEXT[] AS app.order_state[]))
    AND (
        :meta_keys::text[] IS NULL
        OR :meta_values::text[] IS NULL
        OR EXISTS (
            SELECT 1
            FROM jsonb_each_text(payload) kv
            JOIN LATERAL (
                SELECT unnest(:meta_keys::text[]) AS k, unnest(:meta_values::text[]) AS v
            ) AS m ON kv.key = m.k AND kv.value = m.v
        )
    )
    AND (:user_ids::bigint[] IS NULL OR user_id = ANY(:user_ids::bigint[]));

-- name: coupons_and_skus :many
-- source: queue.sql ListWorkerActionSets
-- expect: ⊤ ⊤
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.products (id, sku, title, price) VALUES (1, 's', 't', 1); INSERT INTO store.orders (id, user_id, coupon_code) VALUES (1, 1, 'c'), (2, 1, NULL); INSERT INTO store.order_items (order_id, product_id, qty, unit_price) VALUES (1, 1, 1, 1)
-- witness_params: 1, '{1,2}'
WITH order_products AS MATERIALIZED (
    SELECT o.id, o.coupon_code, i.product_id
    FROM store.orders o
    LEFT JOIN store.order_items i ON i.order_id = o.id
    WHERE o.user_id = :user_id::bigint AND o.id = ANY(:order_ids::bigint[])
), active_products AS MATERIALIZED (
    SELECT p.id, p.sku
    FROM store.products p
    WHERE p.active
)
SELECT op.coupon_code, ap.sku
FROM order_products op
LEFT JOIN active_products ap ON ap.id = op.product_id;

-- name: skus_of_orders :many
-- source: queue.sql ListActionsForWorkersLegacyFallback
-- expect: NN ⊤
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.addresses (id, user_id, line1, city, country) VALUES (1, 1, 'l', 'c', 'fr'); INSERT INTO store.products (id, sku, title, price) VALUES (1, 's', 't', 1); INSERT INTO store.orders (id, user_id, address_id) VALUES (1, 1, 1), (2, 1, 1); INSERT INTO store.order_items (order_id, product_id, qty, unit_price) VALUES (1, 1, 1, 1)
-- witness_params: '{1,2}'
SELECT o.id AS order_id, p.sku
FROM store.orders o
LEFT JOIN store.order_items i ON o.id = i.order_id
LEFT JOIN store.products p ON i.product_id = p.id
WHERE o.id = ANY(:order_ids::bigint[])
    AND o.address_id IS NOT NULL
    AND o.placed_at > NOW() - INTERVAL '5 days'
    AND o.cancelled_at IS NULL;

-- name: min_open_event :one
-- source: queue.sql GetMinUnprocessedQueueItemId
-- expect: NN
WITH new_events AS (
    SELECT id FROM app.events WHERE user_id = :user_id::bigint AND state = 'new' ORDER BY id ASC LIMIT 1
), paid_events AS (
    SELECT id FROM app.events WHERE user_id = :user_id::bigint AND state = 'paid' ORDER BY id ASC LIMIT 1
), shipped_events AS (
    SELECT id FROM app.events WHERE user_id = :user_id::bigint AND state = 'shipped' ORDER BY id ASC LIMIT 1
)
SELECT COALESCE(MIN(id), 0)::bigint AS min_id
FROM (
    SELECT id FROM new_events
    UNION ALL
    SELECT id FROM paid_events
    UNION ALL
    SELECT id FROM shipped_events
) AS combined_events;

-- name: payment_sizes :many
-- source: queue.sql GetQueueSizes
-- expect: NN NN NN
WITH sizes AS (
    SELECT provider, order_id, COUNT(*) AS count
    FROM store.payments
    WHERE refunded = :refunded::boolean
    GROUP BY provider, order_id
)
SELECT s.provider, u.name AS user_name, SUM(s.count)::bigint AS count
FROM sizes s
JOIN store.orders o ON o.id = s.order_id
JOIN store.users u ON u.id = o.user_id
WHERE u.name <> ALL(:excluded_names::text[])
GROUP BY s.provider, u.name;

-- name: payload_values :many
-- source: queue.sql GetQueueSizesByMetadata
-- expect: NN NN NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a'); INSERT INTO app.events (user_id, kind, happened_at, payload) VALUES (1, 'k', '2024-01-01', '{"lang": "en", "last": null}')
-- witness_params: 1, 'la'
-- note: #>> '{}' is the value as text, NULL for a JSON null only, which jsonb_typeof keeps out
WITH working_set AS MATERIALIZED (
    SELECT e.kind, e.payload
    FROM app.events e
    JOIN app.users u ON u.id = e.user_id
    WHERE u.id = :user_id::bigint AND e.payload IS NOT NULL
)
SELECT
    ws.kind,
    kv.key::text AS key,
    (kv.value #>> '{}')::text AS value,
    COUNT(*) AS count
FROM working_set ws
CROSS JOIN LATERAL jsonb_each(ws.payload) AS kv(key, value)
WHERE starts_with(kv.key, :key_prefix::text)
    AND jsonb_typeof(kv.value) IN ('string', 'number', 'boolean')
GROUP BY ws.kind, kv.key, (kv.value #>> '{}');

-- name: excluded_events :many
-- source: queue.sql ListBatchedQueueItemsForStep
-- expect: NN ⊤ NN ⊤ NN ⊤
WITH candidates AS (
    SELECT id, user_id, kind, state, happened_at, score
    FROM app.events
    WHERE user_id = :user_id::bigint OR :user_id::bigint IS NULL
    ORDER BY score DESC, id ASC
    LIMIT COALESCE(:page_size::integer, 1000) + COALESCE(array_length(:exclude_ids::bigint[], 1), 0)
)
SELECT c.*
FROM candidates AS c
WHERE id != ALL(:exclude_ids::bigint[])
ORDER BY score DESC, id ASC
LIMIT COALESCE(:page_size::integer, 1000);

-- name: unpaid_orders :many
-- source: queue.sql ListBatchedQueueItemsToTimeout
-- expect: NN NN ⊤ NN NN ⊤ ⊤ NUL
SELECT
    o.id, o.user_id, o.address_id, o.status, o.placed_at, o.note, o.coupon_code,
    p.provider
FROM store.orders o
LEFT JOIN store.payments p ON (p.order_id = o.id AND p.refunded = FALSE)
WHERE o.placed_at <= NOW()
    AND p.order_id IS NULL
ORDER BY o.id ASC
LIMIT COALESCE(:page_size::integer, 1000);

-- name: activity_of_users :many
-- source: queue.sql ListQueuedTasksForWorkflows
-- expect: NN NN ⊤
SELECT o.user_id, o.placed_at, o.shipped_at
FROM store.orders o
WHERE o.user_id = ANY(:user_ids::BIGINT[])
UNION
SELECT r.user_id, r.created_at, NULL
FROM store.reviews r
WHERE r.user_id = ANY(:user_ids::BIGINT[])
UNION
SELECT u.id, u.created_at, u.deleted_at
FROM store.users u
WHERE u.referrer_id = ANY(:user_ids::BIGINT[]) AND u.is_admin = FALSE;

-- name: categories_without_stock :many
-- source: queue.sql ListUnpausedWorkflowsWithPausedQueueItems
-- expect: NN
SELECT c.id
FROM store.categories c
WHERE c.parent_id IS NULL
    AND EXISTS (
        SELECT 1
        FROM store.products p
        WHERE p.category_id = c.id AND p.stock = 0 AND p.released_on IS NULL
    );

-- name: open_amounts :one
-- source: sandbox.sql CountClaimableSandboxLeases
-- expect: NN NN
WITH unpaid AS (
    SELECT COUNT(*) AS n, COALESCE(SUM(u.amount), 0) AS total
    FROM (
        SELECT p.amount
        FROM store.payments p
        WHERE p.paid_at IS NULL
            AND p.amount > 0
            AND EXISTS (SELECT 1 FROM store.orders o WHERE o.id = p.order_id AND o.cancelled_at IS NULL)
        LIMIT :count_limit::BIGINT
    ) u
), abandoned AS (
    SELECT COUNT(*) AS n, COALESCE(SUM(a.amount), 0) AS total
    FROM (
        SELECT l.amount
        FROM store.orders o
        CROSS JOIN LATERAL (
            SELECT p.amount
            FROM store.payments p
            WHERE p.order_id = o.id AND p.amount > 0
            LIMIT :count_limit::BIGINT
        ) l
        WHERE o.placed_at < now() - INTERVAL '30 days'
        LIMIT :count_limit::BIGINT
    ) a
)
SELECT
    (unpaid.n + abandoned.n)::BIGINT AS payment_count,
    (unpaid.total + abandoned.total)::BIGINT AS total
FROM unpaid, abandoned;

-- name: order_versions :many
-- source: serverless.sql ListServerlessEndpointVersions
-- expect: NN NN
SELECT
    id,
    GREATEST(placed_at, COALESCE(shipped_at, placed_at))::TIMESTAMPTZ AS version
FROM store.orders
WHERE user_id = :user_id::BIGINT
    AND cancelled_at IS NULL
    AND (GREATEST(placed_at, COALESCE(shipped_at, placed_at)), id) > (:after_version::TIMESTAMPTZ, :after_id::BIGINT)
ORDER BY GREATEST(placed_at, COALESCE(shipped_at, placed_at)), id
LIMIT :version_limit::BIGINT;

-- name: max_percent_off :one
-- source: streams.sql GetMaxStreamRetentionHours
-- expect: NN
SELECT GREATEST(COALESCE(MAX(percent_off), 0), :default_percent::integer)::integer AS max_percent
FROM store.coupons
WHERE valid_until IS NULL;

-- name: discounts_by_user :many
-- source: streams.sql ListStreamRetentionDeleteCandidates
-- expect: NN NN
-- note: the second arm's WHERE compares :default_percent, so it is not NULL on a row
SELECT o.user_id, c.percent_off::integer AS percent
FROM store.orders o
JOIN store.coupons c ON c.code = o.coupon_code
WHERE c.percent_off > 0 AND c.percent_off < :max_percent::integer
UNION
SELECT DISTINCT o.user_id, :default_percent::integer
FROM store.orders o
WHERE :default_percent::integer < :max_percent::integer
    AND NOT EXISTS (
        SELECT 1
        FROM store.coupons c
        WHERE c.code = o.coupon_code
    );

-- name: comments_after_cursor :many
-- source: streams.sql ListStreamMessagesAfterCursor
-- expect: NN NN NN ⊤ NN
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO posts (id, author_id, title) VALUES (2, 1, 'a'); INSERT INTO comments (post_id, content) VALUES (2, 'a')
-- witness: INSERT INTO users (id, name) VALUES (2, 'a'); INSERT INTO posts (id, author_id, title) VALUES (3, 2, 'a'); INSERT INTO comments (post_id, author_id, content) VALUES (3, 2, 'a')
-- witness_params: 2, 0, '2024-01-01', NULL, 1
-- witness_params: 3, 0, '2024-01-01', NULL, 1
SELECT id, created_at, post_id, author_id, content
FROM (
    SELECT
        page.*,
        SUM(octet_length(page.content)) OVER (ORDER BY page.id) - octet_length(page.content) AS bytes_before
    FROM (
        SELECT *
        FROM comments
        WHERE post_id = :post_id::int
            AND id > :after_id::bigint
            AND created_at >= :since::timestamptz
        ORDER BY id ASC
        LIMIT :page_size::integer
    ) AS page
) AS sized
WHERE bytes_before < :max_bytes::bigint
ORDER BY id ASC;

-- name: discussion_metadata :one
-- source: streams.sql GetStreamTopicMetadata
-- expect: NN ⊤ NN
WITH topic AS (
    SELECT 1
    FROM posts
    WHERE id = :post_id::int
), latest AS (
    SELECT id, created_at
    FROM comments
    WHERE post_id = :post_id::int AND created_at >= :since::timestamptz
    ORDER BY id DESC
    LIMIT 1
), retained AS (
    SELECT COUNT(*) AS comment_count
    FROM comments
    WHERE post_id = :post_id::int AND created_at >= :since::timestamptz
)
SELECT
    COALESCE(latest.id, 0)::bigint AS latest_id,
    latest.created_at AS latest_created_at,
    retained.comment_count::bigint AS comment_count
FROM retained
LEFT JOIN latest ON true
WHERE EXISTS (SELECT 1 FROM topic);

-- name: product_info :one
-- source: streams.sql GetStreamTopicInfo
-- expect: NN NN ⊤
-- witness: INSERT INTO app.products (sku, title, category) VALUES ('a', 'a', 'a')
-- witness_params: 'a', 'a'
SELECT
    COALESCE(p.stock, 0)::bigint AS stock,
    COALESCE(p.list_price, 0)::bigint AS list_price,
    p.title
FROM (SELECT 1) AS one
LEFT JOIN app.products p ON p.sku = :sku::text AND p.category = :category::text;

-- name: customers :many
-- source: sync.sql ListShardIdentityUsers
-- expect: NN NN NN NUL
SELECT u.id, u.email, u.created_at, u.deleted_at
FROM app.users u
WHERE u.deleted_at IS NULL
    AND EXISTS (
        SELECT FROM app.orders o
        JOIN app.order_items i ON i.order_id = o.id
        WHERE o.user_id = u.id AND o.status <> 'internal' AND o.shipped_at IS NULL
    )
ORDER BY u.id;

-- name: count_counters :one
-- source: rate_limits.sql CountRateLimits
-- expect: NN
WITH matching AS (
    SELECT c.key
    FROM counters c
    WHERE :search::text IS NULL OR c.key LIKE concat('%', :search::text, '%')
    ORDER BY
        CASE WHEN :order_by = 'key ASC' THEN c.key END ASC,
        CASE WHEN :order_by = 'key DESC' THEN c.key END DESC,
        CASE WHEN :order_by = 'value ASC' THEN c.value END ASC,
        CASE WHEN :order_by = 'value DESC' THEN c.value END DESC,
        c.key ASC
    LIMIT 10000
)
SELECT count(matching) AS total
FROM matching;

-- name: events_and_sessions :many
-- source: tasks.sql ListSignalCreatedEventsWithChildLookup
-- expect: NN NN NN ⊤ ⊤ NN
-- witness: INSERT INTO app.events (user_id, kind, ref, happened_at) VALUES (3, 'k', '00000000-0000-0000-0000-000000000001', '2024-01-01')
-- witness_params: '{3}', '{k}'
WITH input AS (
    SELECT
        UNNEST((SELECT :user_ids::BIGINT[])) AS user_id,
        UNNEST((SELECT :kinds::TEXT[])) AS kind
), distinct_users AS (
    SELECT DISTINCT user_id
    FROM input
)
SELECT
    e.id, e.happened_at, e.kind, e.payload, e.ref,
    EXISTS (
        SELECT 1
        FROM sessions s
        WHERE s.token = e.ref AND s.user_id = e.user_id
    )::BOOLEAN AS session_exists
FROM app.events e
JOIN distinct_users du ON e.user_id = du.user_id
WHERE e.kind = ANY(:kinds::TEXT[]);

-- name: shipped_window :many
-- source: tasks.sql ListEvictedTaskRuntimeWindow
-- expect: NN NN NN NN
-- note: orders.user_id is a NOT NULL foreign key: the LEFT JOIN always finds the user, whose email is NOT NULL
WITH shipped AS (
    SELECT o.id, o.user_id, o.shipped_at
    FROM app.orders o
    WHERE o.shipped_at < NOW() - :grace_period::INTERVAL
        AND (o.shipped_at, o.id) > (:min_shipped_at::TIMESTAMPTZ, :min_id::BIGINT)
    ORDER BY o.shipped_at, o.id
    LIMIT :window_size::INTEGER
)
SELECT
    w.id,
    w.shipped_at,
    u.email,
    COALESCE(
        u.is_admin
        AND EXISTS (SELECT 1 FROM app.order_items i WHERE i.order_id = w.id)
        AND NOT EXISTS (SELECT 1 FROM app.order_items i WHERE i.order_id = w.id AND i.note IS NULL),
        FALSE
    )::BOOLEAN AS is_annotated
FROM shipped w
LEFT JOIN app.users u ON u.id = w.user_id
ORDER BY w.shipped_at, w.id;

-- name: payment_statuses :many
-- source: tasks.sql ListTaskRunningStatuses
-- expect: NN NN NN ⊤
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.orders (id, user_id) VALUES (1, 1), (2, 1); INSERT INTO store.payments (order_id, amount, provider) VALUES (1, 1, 'card')
-- witness_params: '{1,2}', '{1,1}', '2024-01-01'
WITH inputs AS (
    SELECT
        UNNEST(:order_ids::bigint[]) AS order_id,
        UNNEST(:user_ids::bigint[]) AS user_id
)
SELECT
    o.id,
    (p.id IS NOT NULL)::BOOLEAN AS has_payment,
    (p.id IS NOT NULL AND p.paid_at IS NOT NULL)::BOOLEAN AS is_paid,
    p.provider
FROM store.orders o
LEFT JOIN store.payments p ON (o.id, FALSE) = (p.order_id, p.refunded)
WHERE o.placed_at >= :since::TIMESTAMPTZ
    AND (o.id, o.user_id) IN (SELECT order_id, user_id FROM inputs);

-- name: order_item_counts :many
-- source: tasks.sql PreflightCheckDAGsForReplay
-- expect: NN ⊤ NN NN NN
-- witness: INSERT INTO store.users (id, email, name) VALUES (5, 'a@x', 'a'); INSERT INTO store.orders (id, user_id) VALUES (5, 5); INSERT INTO store.products (id, sku, title, price) VALUES (2, 'a', 'a', '2.00'); INSERT INTO store.order_items (order_id, product_id, qty, unit_price) VALUES (5, 2, 1, '2.00')
-- witness_params: '{5}'
WITH input AS (
    SELECT UNNEST(:order_ids::bigint[]) AS order_id
), order_counts AS (
    SELECT
        o.id,
        o.coupon_code,
        o.placed_at,
        COUNT(DISTINCT i.product_id) AS product_count,
        COUNT(DISTINCT p.id) AS payment_count
    FROM store.orders o
    JOIN input ON input.order_id = o.id
    JOIN store.order_items i ON i.order_id = o.id
    LEFT JOIN store.payments p ON p.order_id = o.id AND NOT p.refunded
    GROUP BY o.id
)
SELECT c.id, c.coupon_code, c.placed_at, c.product_count, c.payment_count
FROM order_counts c;

-- name: payments_by_customer :many
-- source: tenants.sql GetTenantWorkflowQueueMetrics
-- expect: ⊤ NN NN NN
WITH valid_orders AS (
    SELECT o.id, u.id AS user_id, u.name AS user_name
    FROM store.orders AS o
    LEFT JOIN store.addresses AS a ON o.address_id = a.id
    LEFT JOIN store.users AS u ON a.user_id = u.id
    WHERE o.status IN ('pending', 'paid', 'shipped')
        AND (:cities::text[] IS NULL OR a.city = ANY(:cities::text[]))
)
SELECT
    v.user_id,
    COUNT(p.id) FILTER (WHERE p.provider = 'card') AS card_count,
    COUNT(p.id) FILTER (WHERE p.provider = 'paypal') AS paypal_count,
    COUNT(p.id) FILTER (WHERE p.paid_at IS NULL) AS unpaid_count
FROM valid_orders AS v
LEFT JOIN store.payments AS p ON p.order_id = v.id
GROUP BY v.user_id;

-- name: is_admin_active :one
-- source: ticker.sql IsTenantAlertActive
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a')
-- witness_params: 1
WITH active_admin AS (
    SELECT 1
    FROM app.users
    WHERE id = :user_id::bigint
        AND (deleted_at IS NULL OR deleted_at <= NOW() - INTERVAL '1 day')
        AND is_admin = true
)
SELECT EXISTS (SELECT 1 FROM active_admin) AS is_active, deleted_at AS last_deleted_at
FROM app.users
WHERE id = :user_id::bigint;

-- name: available_stock :many
-- source: workers.sql ListAvailableSlotsForWorkers
-- expect: NN NN
WITH capacities AS (
    SELECT id, stock
    FROM store.products
    WHERE active AND id = ANY(:product_ids::bigint[])
), used AS (
    SELECT
        i.product_id,
        (
            COALESCE(SUM(CASE WHEN o.shipped_at IS NULL THEN i.qty ELSE 0 END), 0)::integer
            + COUNT(DISTINCT o.address_id)::integer
        ) AS used_units
    FROM store.order_items i
    LEFT JOIN store.orders o ON o.id = i.order_id AND o.cancelled_at IS NULL
    WHERE i.product_id = ANY(:product_ids::bigint[])
    GROUP BY i.product_id
)
SELECT c.id, c.stock - COALESCE(u.used_units, 0) AS available
FROM capacities c
LEFT JOIN used u ON c.id = u.product_id;

-- name: product_remaining :one
-- source: workers.sql GetWorkerById
-- expect: NN NN NN ⊤ ⊤ ⊤ ⊤ NN ⊤ ⊤ ⊤
SELECT
    p.*,
    p.stock - (
        SELECT
            COALESCE(SUM(CASE WHEN i.note IS NULL THEN 1 ELSE 0 END), 0)::integer
            + COUNT(DISTINCT i.order_id)::integer
        FROM app.order_items i
        WHERE i.product_id = p.id
    ) AS remaining
FROM app.products p
WHERE p.id = :id::bigint;

-- name: clients_by_user :many
-- source: workers.sql ListActiveSDKsPerTenant
-- expect: NN NN NN NN NN
SELECT
    user_id,
    COALESCE(payload->>'language', 'unknown')::TEXT AS language,
    COALESCE(payload->>'version', 'unknown') AS version,
    COALESCE(state::TEXT, 'unknown') AS state,
    COUNT(*) AS count
FROM app.events
WHERE user_id IS NOT NULL
    AND happened_at > NOW() - INTERVAL '5 days'
    AND NOT EXISTS (
        SELECT 1
        FROM app.users u
        WHERE u.id = app.events.user_id AND u.is_admin
    )
GROUP BY user_id, payload->>'language', payload->>'version', state;

-- name: expected_partitions_exist :one
-- source: tasks.sql EnsureTablePartitionsExist
-- expect: NN
WITH tomorrow_date AS (
    SELECT (NOW() + INTERVAL '1 day')::date AS date
), expected_partitions AS (
    SELECT 'events_' || to_char((SELECT date FROM tomorrow_date), 'YYYY') AS expected_partition_name
    UNION ALL
    SELECT 'audit_log_' || to_char((SELECT date FROM tomorrow_date), 'YYYY')
), partition_check AS (
    SELECT
        COUNT(*) AS total_tables,
        COUNT(pt.tablename) AS existing_partitions
    FROM expected_partitions ep
    LEFT JOIN pg_catalog.pg_tables pt ON pt.tablename = ep.expected_partition_name
)
SELECT CASE WHEN existing_partitions = total_tables THEN TRUE ELSE FALSE END AS all_exist
FROM partition_check;

-- name: lock_open_orders :many
-- source: workers.sql LockDeadOperatorWorkers
-- expect: NN
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'a'); INSERT INTO store.orders (user_id) VALUES (1)
-- witness_params: 1, 0
SELECT o.id
FROM store.orders o
WHERE o.user_id = :user_id::bigint
    AND o.id <> :keep_order_id::bigint
    AND (o.status = 'pending' OR o.coupon_code <> '')
    AND NOT (
        o.status = 'pending'
        AND EXISTS (
            SELECT 1
            FROM store.payments p
            WHERE p.order_id = o.id AND p.paid_at > NOW() - INTERVAL '15 seconds'
        )
    )
ORDER BY o.id
FOR UPDATE;
