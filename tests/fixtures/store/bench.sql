-- the bench corpus: a shop with domains, an enum and money amounts

-- name: bshop_000 :many
-- expect: NN NN NN ⊤
-- witness: INSERT INTO store.users (id, email, name, nickname) VALUES (1, 'a@x', 'n', NULL)
-- witness_params: 1
SELECT id, email, name, nickname FROM store.users WHERE id = :p1;

-- name: bshop_001 :many
-- expect: NN NN ⊤ ⊤
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'n')
-- witness_params: 5
SELECT u.id, u.name, a.city, a.zip FROM store.users u LEFT JOIN store.addresses a ON a.user_id = u.id AND a.is_default WHERE u.deleted_at IS NULL ORDER BY u.id LIMIT :p1;

-- name: bshop_002 :many
-- expect: NN NN NN ⊤ ⊤ ⊤
SELECT o.id, o.status, o.placed_at, o.shipped_at, p.amount, p.paid_at FROM store.orders o LEFT JOIN store.payments p ON p.order_id = o.id WHERE o.user_id = :p1 ORDER BY o.placed_at DESC;

-- name: bshop_003 :many
-- expect: NN NN NN ⊤
SELECT p.id, p.title, COALESCE(p.discount_price, p.price) AS price, c.name AS category FROM store.products p LEFT JOIN store.categories c ON c.id = p.category_id WHERE p.active AND p.stock > 0 AND (:p1::bigint IS NULL OR p.category_id = :p1);

-- name: bshop_004 :many
-- expect: NN NN NN NN
SELECT o.id, ot.total, ot.n_items, u.email FROM store.orders o JOIN store.order_totals ot ON ot.order_id = o.id JOIN store.users u ON u.id = o.user_id WHERE o.status = 'paid' AND o.placed_at >= :p1;

-- name: bshop_005 :many
-- expect: NN ⊤ ⊤
SELECT count(*) AS n, sum(amount) AS revenue, max(paid_at) AS last_payment FROM store.payments WHERE paid_at >= :p1 AND NOT refunded;

-- name: bshop_006 :many
-- expect: NN NN NN ⊤
SELECT u.id, u.name, (SELECT count(*) FROM store.orders o WHERE o.user_id = u.id) AS n_orders, (SELECT max(o.placed_at) FROM store.orders o WHERE o.user_id = u.id) AS last_order FROM store.users u WHERE u.created_at > :p1;

-- name: bshop_007 :many
-- expect: NN NN ⊤
SELECT c.id, c.name, parent.name AS parent_name FROM store.categories c LEFT JOIN store.categories parent ON parent.id = c.parent_id ORDER BY c.name;

-- name: bshop_008 :many
-- expect: NN NN NN ⊤ ⊤
-- witness: INSERT INTO store.products (id, sku, title, price) VALUES (1, 's', 't', 1); INSERT INTO store.reviews (product_id, user_id, rating, title) VALUES (1, NULL, 5, NULL)
-- witness_params: 1
SELECT p.id, p.title, r.rating, r.title AS review_title, ru.name AS reviewer FROM store.products p JOIN store.reviews r ON r.product_id = p.id LEFT JOIN store.users ru ON ru.id = r.user_id WHERE p.id = :p1 ORDER BY r.created_at DESC LIMIT 20;

-- name: bshop_009 :many
-- expect: NN NN NN NN
WITH paid AS (SELECT order_id, sum(amount) AS paid FROM store.payments WHERE paid_at IS NOT NULL GROUP BY order_id) SELECT o.id, ot.total, COALESCE(paid.paid, 0) AS paid, ot.total - COALESCE(paid.paid, 0) AS due FROM store.orders o JOIN store.order_totals ot ON ot.order_id = o.id LEFT JOIN paid ON paid.order_id = o.id WHERE o.status IN ('pending', 'paid');

-- name: bshop_010 :many
-- expect: NN NN ⊤
SELECT o.id, CASE WHEN o.cancelled_at IS NOT NULL THEN 'cancelled' WHEN o.shipped_at IS NOT NULL THEN 'shipped' ELSE 'open' END AS state, o.note FROM store.orders o WHERE o.user_id = :p1;

-- name: bshop_011 :many
-- expect: NN NN NN NN
SELECT p.sku, p.title, p.stock, oi.qty FROM store.order_items oi JOIN store.products p ON p.id = oi.product_id WHERE oi.order_id = :p1 AND p.stock < oi.qty;

-- name: bshop_012 :many
-- expect: NN
SELECT u.email FROM store.users u WHERE NOT EXISTS (SELECT 1 FROM store.orders o WHERE o.user_id = u.id) AND u.marketing_opt_in;

-- name: bshop_013 :many
-- expect: NN NN ⊤ NN ⊤ NN
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'n'); INSERT INTO store.addresses (user_id, line1, city, zip, country) VALUES (1, 'l', 'c', NULL, 'fr')
-- witness_params: 1
SELECT a.id, a.line1, a.line2, a.city, a.zip, a.country FROM store.addresses a WHERE a.user_id = :p1 ORDER BY a.is_default DESC, a.id;

-- name: bshop_014 :many
-- expect: NN NN
SELECT p.id, p.title FROM store.products p WHERE p.price BETWEEN :p1 AND :p2 AND p.active ORDER BY p.price;

-- name: bshop_015 :many
-- expect: NN NN NN
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'n'); INSERT INTO store.users (id, email, name, referrer_id) VALUES (2, 'b@x', 'm', 1)
-- note: u.referrer_id is not NULL and its foreign key finds the referrer
SELECT u.id, u.name, ref.name AS referrer FROM store.users u LEFT JOIN store.users ref ON ref.id = u.referrer_id WHERE u.referrer_id IS NOT NULL;

-- name: bshop_016 :many
-- expect: NN NN NN
SELECT date_trunc('day', o.placed_at) AS day, count(*) AS n, count(o.shipped_at) AS shipped FROM store.orders o WHERE o.placed_at >= now() - interval '30 days' GROUP BY 1 ORDER BY 1;

-- name: bshop_017 :many
-- expect: NN NN NN NN ⊤
-- witness: INSERT INTO store.categories (id, name, slug) VALUES (1, 'c', 's'); INSERT INTO store.products (id, sku, title, price, category_id) VALUES (1, 's', 't', 1, 1)
-- witness_params: 'c'
SELECT pc.id, pc.title, pc.effective_price, pc.in_stock, pc.avg_rating FROM store.product_cards pc WHERE pc.category = :p1;

-- name: bshop_018 :many
-- expect: NN ⊤ ⊤
SELECT au.display_name, ulo.order_id, ulo.placed_at FROM store.active_users au JOIN store.user_last_order ulo ON ulo.user_id = au.id;

-- name: bshop_019 :many
-- expect: NN NN ⊤ ⊤
SELECT o.id, o.coupon_code, c.percent_off, c.amount_off FROM store.orders o LEFT JOIN store.coupons c ON c.code = o.coupon_code WHERE o.coupon_code IS NOT NULL AND (c.valid_until IS NULL OR c.valid_until >= o.placed_at::date);

-- name: bshop_020 :many
-- expect: NN NN NN[⊤] ⊤
-- witness: INSERT INTO store.products (id, sku, title, price, tags, attrs) VALUES (1, 's', 't', 1, '{sale}', '{"color": "red"}')
-- witness_params: 'sale'
SELECT p.id, p.title, p.tags, p.attrs ->> 'color' AS color FROM store.products p WHERE :p1 = ANY (p.tags);

-- name: bshop_021 :many
-- expect: NN NN NN
SELECT r.product_id, avg(r.rating) AS avg_rating, count(*) AS n FROM store.reviews r GROUP BY r.product_id HAVING count(*) >= :p1;

-- name: bshop_022 :many
-- expect: NN NN ⊤
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'n'); INSERT INTO store.addresses (id, user_id, line1, city, country) VALUES (1, 1, 'l', 'c', 'fr'); INSERT INTO store.orders (user_id, address_id, status, placed_at, shipped_at) VALUES (1, 1, 'shipped', '2024-01-01', '2024-02-01')
SELECT o.id, u.email, a.city FROM store.orders o JOIN store.users u ON u.id = o.user_id LEFT JOIN store.addresses a ON a.id = o.address_id WHERE o.status = 'shipped' AND o.shipped_at > o.placed_at + interval '7 days';

-- name: bshop_023 :many
-- expect: NN NN ⊤
-- witness: INSERT INTO store.users (id, email, name, phone) VALUES (1, 'x@example.com', 'n', NULL)
SELECT u.id, u.email, u.phone FROM store.users u WHERE (u.phone IS NOT NULL OR u.email LIKE '%@example.com') AND u.deleted_at IS NULL;

-- name: bshop_024 :many
-- expect: NN NN
SELECT oi.order_id, sum(oi.qty * oi.unit_price * (1 - COALESCE(oi.discount, 0) / 100)) AS net FROM store.order_items oi GROUP BY oi.order_id;

-- name: bshop_025 :many
-- expect: NN NN NN ⊤
SELECT p.id, p.title, COALESCE(c.name, 'Uncategorized') AS category, NULLIF(p.description, '') AS description FROM store.products p LEFT JOIN store.categories c ON c.id = p.category_id;

-- name: bshop_026 :many
-- expect: NN NN ⊤ ⊤
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@x', 'n')
-- witness_params: '{1}'
SELECT u.id, u.name, o.id AS order_id, o.status FROM store.users u LEFT JOIN store.orders o ON o.user_id = u.id AND o.status <> 'cancelled' WHERE u.id = ANY (:p1::bigint[]);

-- name: bshop_027 :many
-- expect: NN NN NN ⊤ ⊤
SELECT p.id, p.title, p.price, p.discount_price, CASE WHEN p.discount_price IS NOT NULL AND p.discount_price < p.price THEN round(100 * (1 - p.discount_price / p.price)) END AS pct_off FROM store.products p WHERE p.active;

-- name: bshop_028 :many
-- expect: NN NN NN
SELECT id, title, released_on FROM store.products WHERE released_on IS NOT NULL AND released_on BETWEEN :p1 AND :p2;

-- name: bshop_029 :many
-- expect: NN NN NN
SELECT u.id, count(o.id) AS n_orders, COALESCE(sum(ot.total), 0) AS spent FROM store.users u LEFT JOIN store.orders o ON o.user_id = u.id LEFT JOIN store.order_totals ot ON ot.order_id = o.id GROUP BY u.id;

-- name: bshop_030 :many
-- expect: NN NN NN NN
SELECT o.id, o.status, p.provider, p.failure_reason FROM store.orders o JOIN store.payments p ON p.order_id = o.id WHERE p.paid_at IS NULL AND p.failure_reason IS NOT NULL;

-- name: bshop_031 :many
-- expect: NN NN NN
SELECT 'order' AS kind, o.id, o.placed_at AS at FROM store.orders o WHERE o.user_id = :p1 UNION ALL SELECT 'review', r.id, r.created_at FROM store.reviews r WHERE r.user_id = :p1 ORDER BY at DESC;

-- name: bshop_032 :many
-- expect: NN ⊤ NN
SELECT c.code, c.max_uses, (SELECT count(*) FROM store.orders o WHERE o.coupon_code = c.code) AS used FROM store.coupons c WHERE c.valid_until IS NULL OR c.valid_until >= current_date;

-- name: bshop_033 :many
-- expect: NN NN NN
SELECT p.id, p.title, s.sold FROM store.products p JOIN (SELECT oi.product_id, sum(oi.qty) AS sold FROM store.order_items oi JOIN store.orders o ON o.id = oi.order_id WHERE o.status IN ('paid', 'shipped') GROUP BY oi.product_id) s ON s.product_id = p.id ORDER BY s.sold DESC LIMIT 10;

-- name: bshop_034 :many
-- expect: NN NN ⊤ NN
SELECT u.id, u.name, u.nickname, u.created_at FROM store.users u WHERE lower(u.email) = lower(:p1);

-- name: bshop_035 :many
-- expect: NN NN NN
SELECT o.id, o.placed_at, EXISTS (SELECT 1 FROM store.payments p WHERE p.order_id = o.id AND p.paid_at IS NOT NULL) AS is_paid FROM store.orders o WHERE o.user_id = :p1;

-- name: bshop_036 :many
-- expect: NN NN NN
-- witness: INSERT INTO store.categories (id, parent_id, name, slug) VALUES (1, NULL, 'a', 'a'), (2, 1, 'b', 'b'); INSERT INTO store.products (id, sku, title, price, category_id, stock) VALUES (1, 's', 't', 1, 2, 0)
-- witness_params: 5, 1
SELECT p.id, p.title, p.stock FROM store.products p WHERE p.stock <= :p1 AND p.active AND p.category_id IN (SELECT id FROM store.categories WHERE parent_id = :p2);

-- name: bshop_037 :many
-- expect: NN NN ⊤
WITH ranked AS (SELECT r.*, row_number() OVER (PARTITION BY r.product_id ORDER BY r.created_at DESC) AS rn FROM store.reviews r) SELECT product_id, rating, body FROM ranked WHERE rn = 1;

-- name: bshop_038 :many
-- expect: NN NN NN NN NN
SELECT u.id, a.city, o.id AS order_id, oi.product_id, p.title FROM store.users u JOIN store.addresses a ON a.user_id = u.id JOIN store.orders o ON o.address_id = a.id JOIN store.order_items oi ON oi.order_id = o.id JOIN store.products p ON p.id = oi.product_id WHERE u.id = :p1;

-- name: bshop_039 :many
-- expect: NN NN NN NN ⊤ ⊤
SELECT o.id, o.status, u.name, COALESCE(a.city, 'n/a') AS city, pay.amount, pay.provider FROM store.orders o JOIN store.users u ON u.id = o.user_id LEFT JOIN store.addresses a ON a.id = o.address_id LEFT JOIN LATERAL (SELECT p.amount, p.provider FROM store.payments p WHERE p.order_id = o.id ORDER BY p.paid_at DESC NULLS LAST LIMIT 1) pay ON true WHERE o.placed_at BETWEEN :p1 AND :p2 AND (o.status = 'paid' OR o.status = 'shipped');

-- name: bshop_040 :many
-- expect: NN NN ⊤
-- witness: INSERT INTO store.users (id, email, name) VALUES (2, 'a@x', 'n')
-- witness_params: 1
SELECT u.id, u.email, CASE WHEN u.deleted_at IS NULL AND NOT u.is_admin THEN 'user' WHEN u.is_admin THEN 'admin' END AS role FROM store.users u WHERE u.id > :p1 ORDER BY u.id LIMIT 100;

-- name: bshop_041 :many
-- expect: ⊤ NN NN
SELECT p.category_id, count(*) FILTER (WHERE p.stock = 0) AS out_of_stock, count(*) AS n FROM store.products p GROUP BY p.category_id;
