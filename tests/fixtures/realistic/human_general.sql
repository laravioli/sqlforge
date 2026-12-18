-- application queries on joins, CASE, IN, EXISTS, ANY/ALL, subqueries, CTEs, set operations, aggregates, row comparisons

-- name: general_000 :many
-- expect: NN NN
SELECT u.id, u.email FROM app.users u WHERE u.deleted_at IS NULL ORDER BY u.created_at DESC LIMIT 50;

-- name: general_001 :many
-- expect: NN ⊤ NN
SELECT u.id, u.name, u.manager_id FROM app.users u WHERE u.manager_id IS NOT NULL;

-- name: general_002 :many
-- expect: NN NN
SELECT o.id, u.name FROM app.orders o JOIN app.users u ON u.id = o.user_id WHERE u.name IS NOT NULL;

-- name: general_003 :many
-- expect: NN ⊤
SELECT o.id, a.city FROM app.orders o JOIN app.users u ON u.id = o.user_id LEFT JOIN app.addresses a ON a.user_id = u.id AND a.is_default;

-- name: general_004 :many
-- expect: NN NN NN
-- witness: INSERT INTO app.products (id, sku, title) VALUES (1, 's', 't'); INSERT INTO app.reviews (product_id, rating) VALUES (1, 5)
SELECT p.id, p.title, r.rating FROM app.products p LEFT JOIN app.reviews r ON r.product_id = p.id WHERE r.rating >= 4;

-- name: general_005 :many
-- expect: NN NUL
SELECT p.id, r.id AS review_id FROM app.products p LEFT JOIN app.reviews r ON r.product_id = p.id WHERE r.id IS NULL;

-- name: general_006 :many
-- expect: NN NN
SELECT p.id, p.title FROM app.products p WHERE NOT EXISTS (SELECT 1 FROM app.reviews r WHERE r.product_id = p.id);

-- name: general_007 :many
-- expect: ⊤ NN
SELECT r.id, p.title FROM app.reviews r RIGHT JOIN app.products p ON p.id = r.product_id;

-- name: general_008 :many
-- expect: NN ⊤
-- note: orders.user_id is a NOT NULL foreign key to users: every order meets its user, so the join never pads the user side (corrected 2026-12-17, was ⊤ ⊤)
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'), (2, 'b@x'); INSERT INTO app.orders (user_id, status, created_at) VALUES (1, 'new', now())
SELECT u.id AS uid, o.id AS oid FROM app.users u FULL JOIN app.orders o ON o.user_id = u.id;

-- name: general_009 :many
-- expect: NN ⊤
SELECT u.id AS uid, o.id AS oid FROM app.users u FULL JOIN app.orders o ON o.user_id = u.id WHERE u.id IS NOT NULL;

-- name: general_010 :many
-- expect: NN
SELECT COALESCE(u.id, o.user_id) AS uid FROM app.users u FULL JOIN app.orders o ON o.user_id = u.id;

-- name: general_011 :many
-- expect: NN NN ⊤ NN
SELECT o.status, count(*) AS n, sum(o.total) AS total, max(o.created_at) AS last FROM app.orders o GROUP BY o.status;

-- name: general_012 :many
-- expect: NN NN
SELECT o.user_id, count(o.coupon) AS with_coupon FROM app.orders o GROUP BY o.user_id;

-- name: general_013 :many
-- expect: NN ⊤
SELECT o.user_id, avg(o.total) AS avg_total FROM app.orders o GROUP BY o.user_id HAVING count(*) > 2;

-- name: general_014 :many
-- expect: ⊤
SELECT max(o.total) AS m FROM app.orders o;

-- name: general_015 :many
-- expect: NN NN
SELECT count(*) AS n, count(DISTINCT o.user_id) AS users FROM app.orders o;

-- name: general_016 :many
-- expect: NN NN
SELECT u.id, row_number() OVER (ORDER BY u.created_at) AS rn FROM app.users u;

-- name: general_017 :many
-- expect: NN ⊤
SELECT o.id, lag(o.total) OVER (PARTITION BY o.user_id ORDER BY o.created_at) AS prev FROM app.orders o;

-- name: general_018 :many
-- expect: NN ⊤
SELECT o.id, sum(o.total) OVER (PARTITION BY o.user_id) AS user_total FROM app.orders o;

-- name: general_019 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, created_at) SELECT 1, 'new', now() FROM generate_series(1, 6)
SELECT x.user_id, x.n FROM (SELECT o.user_id, count(*) AS n FROM app.orders o GROUP BY o.user_id) x WHERE x.n > 5;

-- name: general_020 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, total, created_at) VALUES (1, 'paid', 10, now())
WITH paid AS (SELECT o.* FROM app.orders o WHERE o.status = 'paid') SELECT p.id, p.total FROM paid p WHERE p.total IS NOT NULL;

-- name: general_021 :many
-- expect: NN NN ⊤
WITH u2 AS (SELECT u.id, u.name FROM app.users u WHERE u.name IS NOT NULL) SELECT u2.id, u2.name, o.id AS oid FROM u2 LEFT JOIN app.orders o ON o.user_id = u2.id;

-- name: general_022 :many
-- expect: NN NN
SELECT u.id, u.email FROM app.users u WHERE u.id IN (SELECT o.user_id FROM app.orders o WHERE o.total > 100);

-- name: general_023 :many
-- expect: NN
SELECT u.id FROM app.users u WHERE u.manager_id NOT IN (SELECT m.id FROM app.users m WHERE m.is_admin);

-- name: general_024 :many
-- expect: NN ⊤
SELECT u.id, u.manager_id FROM app.users u WHERE u.manager_id NOT IN (SELECT m.id FROM app.users m WHERE m.is_admin);

-- name: general_025 :many
-- expect: NN ⊤
SELECT p.id, p.price FROM app.products p WHERE p.price >= ALL (SELECT p2.price FROM app.products p2 WHERE p2.category = p.category AND p2.price IS NOT NULL);

-- name: general_026 :many
-- expect: NN NN
SELECT p.id, p.price FROM app.products p WHERE p.price > ANY (SELECT i.unit_price FROM app.order_items i);

-- name: general_027 :many
-- expect: NN NN
-- note: orders.user_id is a NOT NULL foreign key to users: the subquery always finds its user, whose email is NOT NULL (corrected 2026-12-17, was NN ⊤)
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, created_at) VALUES (1, 'new', now())
SELECT o.id, (SELECT u.email FROM app.users u WHERE u.id = o.user_id) AS email FROM app.orders o;

-- name: general_028 :many
-- expect: NN ⊤
SELECT o.id, (SELECT max(i.qty) FROM app.order_items i WHERE i.order_id = o.id) AS max_qty FROM app.orders o;

-- name: general_029 :many
-- expect: NN NN
SELECT u.id, CASE WHEN u.deleted_at IS NOT NULL THEN 'deleted' WHEN u.is_admin THEN 'admin' ELSE 'user' END AS kind FROM app.users u;

-- name: general_030 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.products (id, sku, title, category) VALUES (1, 's', 't', 'books')
SELECT p.id, CASE p.category WHEN 'books' THEN 0.05 WHEN 'food' THEN 0.1 END AS tax FROM app.products p;

-- name: general_031 :many
-- expect: NN NN
SELECT p.id, CASE WHEN p.stock IS NULL THEN 'unknown' WHEN p.stock = 0 THEN 'out' ELSE 'in' END AS availability FROM app.products p;

-- name: general_032 :many
-- expect: NN NN
SELECT o.id, CASE WHEN o.total > 1000 THEN o.total * 0.9 ELSE o.total END AS net FROM app.orders o WHERE o.total IS NOT NULL;

-- name: general_033 :many
-- expect: NN NN NN
SELECT o.id, COALESCE(o.coupon, '') AS coupon, COALESCE(o.total, 0) AS total FROM app.orders o;

-- name: general_034 :many
-- expect: NN NN
SELECT o.id, COALESCE(o.shipped_at, o.created_at, now()) AS ts FROM app.orders o;

-- name: general_035 :many
-- expect: NN ⊤
SELECT o.id, NULLIF(o.total, 0) AS total FROM app.orders o WHERE o.total IS NOT NULL;

-- name: general_036 :many
-- expect: NN ⊤
SELECT u.id, u.name FROM app.users u WHERE u.name IS NOT DISTINCT FROM :p1;

-- name: general_037 :many
-- expect: NN NN
SELECT u.id, u.name FROM app.users u WHERE u.name IS DISTINCT FROM NULL;

-- name: general_038 :many
-- expect: NN NN
SELECT r.id, r.rating FROM app.reviews r WHERE r.rating IS NOT NULL AND r.rating NOT BETWEEN 2 AND 4;

-- name: general_039 :many
-- expect: NN NN
SELECT r.id, r.rating FROM app.reviews r WHERE r.rating BETWEEN SYMMETRIC 5 AND 1;

-- name: general_040 :many
-- expect: NN NN
-- witness: INSERT INTO app.reviews (product_id, body) VALUES (1, 'great')
SELECT r.id, r.body FROM app.reviews r WHERE r.body ILIKE '%great%' OR r.body ILIKE '%good%';

-- name: general_041 :many
-- expect: NN NN
SELECT r.id, r.body FROM app.reviews r WHERE r.body NOT LIKE '%spam%';

-- name: general_042 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'ADMIN@x')
SELECT u.id, u.email FROM app.users u WHERE u.email ~* '^admin@';

-- name: general_043 :many
-- expect: NN NN
SELECT u.id, u.tags FROM app.users u WHERE u.tags && :p1::text[];

-- name: general_044 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"beta": true}')
SELECT u.id, u.settings FROM app.users u WHERE u.settings @> '{"beta": true}';

-- name: general_045 :many
-- expect: NN NN
SELECT u.id, u.settings FROM app.users u WHERE u.settings ?| ARRAY['a', 'b'];

-- name: general_046 :many
-- expect: NN NN
SELECT u.id, u.is_admin OR u.manager_id IS NULL AS top FROM app.users u;

-- name: general_047 :many
-- expect: NN NN
SELECT p.id, p.discontinued IS TRUE AS gone FROM app.products p;

-- name: general_048 :many
-- expect: NN ⊤
SELECT p.id, NOT p.discontinued AS available FROM app.products p;

-- name: general_049 :many
-- expect: NN ⊤
SELECT p.id, p.discontinued FROM app.products p WHERE p.discontinued IS NOT FALSE;

-- name: general_050 :many
-- expect: NN NN
SELECT p.id, p.discontinued FROM app.products p WHERE NOT p.discontinued;

-- name: general_051 :many
-- expect: NN ⊤
SELECT p.id, p.stock > 0 AS in_stock FROM app.products p;

-- name: general_052 :many
-- expect: NN NN
SELECT p.id, p.stock > 0 AS in_stock FROM app.products p WHERE p.stock IS NOT NULL;

-- name: general_053 :many
-- expect: NN NN
SELECT o.id, o.created_at FROM app.orders o WHERE (o.created_at, o.id) > (:p1, :p2) ORDER BY 2, 1 LIMIT 20;

-- name: general_054 :many
-- expect: NN NN
SELECT o.id, o.shipped_at FROM app.orders o WHERE (o.shipped_at, o.id) > (:p1, :p2);

-- name: general_055 :many
-- expect: NN NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.addresses (user_id, city, zip, country) VALUES (1, 'Paris', '75001', 'FR')
-- witness_params: 'Paris', '75001'
SELECT a.user_id, a.city, a.zip FROM app.addresses a WHERE (a.city, a.zip) = (:p1, :p2);

-- name: general_056 :many
-- expect: NN NN
SELECT a.user_id, a.city FROM app.addresses a WHERE (a.city, a.zip) IS NOT NULL;

-- name: general_057 :many
-- expect: NN NUL
SELECT a.user_id, a.city FROM app.addresses a WHERE (a.city, a.zip) IS NULL;

-- name: general_058 :many
-- expect: NN ⊤
SELECT a.user_id, a.city FROM app.addresses a WHERE NOT ((a.city, a.zip) IS NULL);

-- name: general_059 :many
-- expect: NN ⊤
SELECT u.id, x.city FROM app.users u LEFT JOIN LATERAL (SELECT a.city FROM app.addresses a WHERE a.user_id = u.id ORDER BY a.is_default DESC LIMIT 1) x ON true;

-- name: general_060 :many
-- expect: NN NN
SELECT u.id, x.city FROM app.users u JOIN LATERAL (SELECT a.city FROM app.addresses a WHERE a.user_id = u.id AND a.city IS NOT NULL LIMIT 1) x ON true;

-- name: general_061 :many
-- expect: NN NN
SELECT u.id, u.email FROM app.users u WHERE u.is_admin UNION SELECT m.id, m.email FROM app.users m WHERE m.manager_id IS NULL;

-- name: general_062 :many
-- expect: NN
SELECT o.coupon FROM app.orders o WHERE o.coupon IS NOT NULL INTERSECT SELECT r.body FROM app.reviews r;

-- name: general_063 :many
-- expect: ⊤
SELECT o.coupon FROM app.orders o EXCEPT SELECT r.body FROM app.reviews r WHERE r.body IS NOT NULL;

-- name: general_064 :many
-- expect: ⊤
SELECT DISTINCT p.category FROM app.products p;

-- name: general_065 :many
-- expect: NN ⊤
SELECT DISTINCT ON (o.user_id) o.user_id, o.total FROM app.orders o ORDER BY o.user_id, o.created_at DESC;

-- name: general_066 :many
-- expect: NN ⊤
SELECT u.id, u.name FROM app.users u ORDER BY u.name NULLS LAST LIMIT 10 OFFSET :p1;

-- name: general_067 :many
-- expect: NN NN NN
SELECT i.order_id, i.qty * i.unit_price AS amount, i.qty::numeric / 2 AS half FROM app.order_items i;

-- name: general_068 :many
-- expect: NN NN
SELECT i.order_id, i.unit_price - COALESCE(p.price, 0) AS diff FROM app.order_items i JOIN app.products p ON p.id = i.product_id;

-- name: general_069 :many
-- expect: NN ⊤
SELECT o.id, o.total + 5 AS with_fee FROM app.orders o;

-- name: general_070 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, total, created_at) VALUES (1, 'refunded', 10, now())
SELECT o.id, -o.total AS refund FROM app.orders o WHERE o.status = 'refunded' AND o.total IS NOT NULL;

-- name: general_071 :many
-- expect: NN NN
SELECT u.id, u.email || ' <' || COALESCE(u.name, '?') || '>' AS label FROM app.users u;

-- name: general_072 :many
-- expect: NN ⊤
SELECT u.id, u.name || ' (admin)' AS label FROM app.users u WHERE u.is_admin;

-- name: general_073 :many
-- expect: NN NN
SELECT u.id, u.tags || ARRAY['new'] AS tags FROM app.users u;

-- name: general_074 :many
-- expect: NN ⊤
SELECT u.id, array_length(u.tags, 1) AS n FROM app.users u;

-- name: general_075 :many
-- expect: NN ⊤
SELECT u.id, u.tags[1] AS first_tag FROM app.users u;

-- name: general_076 :many
-- expect: NN NN
SELECT o.id, o.total FROM app.orders o WHERE o.total > (SELECT avg(o2.total) FROM app.orders o2 WHERE o2.user_id = o.user_id);

-- name: general_077 :many
-- expect: NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (id, user_id, status, created_at) VALUES (1, 1, 'new', now()); INSERT INTO app.products (id, sku, title) VALUES (1, 's', 't'); INSERT INTO app.order_items (order_id, product_id, qty, unit_price) VALUES (1, 1, 6, 1)
SELECT o.id FROM app.orders o WHERE EXISTS (SELECT 1 FROM app.order_items i WHERE i.order_id = o.id AND i.qty > 5) AND o.coupon IS NULL;

-- name: general_078 :many
-- expect: NN ⊤
SELECT o.id, o.coupon FROM app.orders o WHERE o.coupon IN ('A', 'B') OR o.coupon IS NULL;

-- name: general_079 :many
-- expect: NN NN
SELECT o.id, o.coupon FROM app.orders o WHERE o.coupon NOT IN ('A', 'B');

-- name: general_080 :many
-- expect: NN NN
SELECT o.id, o.coupon FROM app.orders o WHERE NOT (o.coupon IN ('A', 'B'));

-- name: general_081 :many
-- expect: NN ⊤
SELECT o.id, o.coupon IN ('A', 'B') AS promo FROM app.orders o;

-- name: general_082 :many
-- expect: NN NN
SELECT u.id, (u.manager_id IS NULL) = u.is_admin AS consistent FROM app.users u;

-- name: general_083 :many
-- expect: NN ⊤ ⊤
SELECT u.id, m.id AS mid, mm.id AS mmid FROM app.users u LEFT JOIN app.users m ON m.id = u.manager_id LEFT JOIN app.users mm ON mm.id = m.manager_id;

-- name: general_084 :many
-- expect: NN NN
SELECT u.id, m.email FROM app.users u LEFT JOIN app.users m ON m.id = u.manager_id WHERE m.is_admin;

-- name: general_085 :many
-- expect: NN ⊤
SELECT u.id, m.email FROM app.users u LEFT JOIN app.users m ON m.id = u.manager_id WHERE NOT m.is_admin OR m.id IS NULL;

-- name: general_086 :many
-- expect: NN ⊤ ⊤
SELECT o.id, i.product_id, p.title FROM app.orders o LEFT JOIN app.order_items i ON i.order_id = o.id LEFT JOIN app.products p ON p.id = i.product_id;

-- name: general_087 :many
-- expect: NN ⊤ ⊤
SELECT o.id, i.product_id, p.title FROM app.orders o LEFT JOIN (app.order_items i JOIN app.products p ON p.id = i.product_id) ON i.order_id = o.id;

-- name: general_088 :many
-- expect: NN NN
SELECT o.id, p.title FROM app.orders o JOIN app.order_items i ON i.order_id = o.id JOIN app.products p ON p.id = i.product_id WHERE p.discontinued IS NOT TRUE;

-- name: general_089 :many
-- expect: NN NN
SELECT u.id, count(o.id) AS n FROM app.users u LEFT JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: general_090 :many
-- expect: NN ⊤
SELECT u.id, max(o.created_at) AS last_order FROM app.users u LEFT JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: general_091 :many
-- expect: NN NN
SELECT u.id, bool_or(o.status = 'paid') AS ever_paid FROM app.users u JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: general_092 :many
-- expect: NN ⊤
SELECT u.id, string_agg(o.coupon, ',') AS coupons FROM app.users u JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: general_093 :many
-- expect: NN NN
SELECT u.id, array_agg(o.id) AS orders FROM app.users u JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: general_094 :many
-- expect: NN NN
SELECT u.id, COALESCE(array_agg(o.id) FILTER (WHERE o.status = 'paid'), '{}') AS paid FROM app.users u LEFT JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: general_095 :many
-- expect: NN NN
SELECT p.category, count(*) FILTER (WHERE p.stock = 0) AS out_of_stock FROM app.products p WHERE p.category IS NOT NULL GROUP BY p.category;

-- name: general_096 :many
-- expect: ⊤ NN
SELECT p.category, min(p.price) AS cheapest FROM app.products p GROUP BY p.category HAVING min(p.price) IS NOT NULL;

-- name: general_097 :many
-- expect: NN
SELECT o.id FROM app.orders o WHERE o.id = :p1 FOR UPDATE;

-- name: general_098 :many
-- expect: NN NN
SELECT u.id, u.created_at FROM app.users u WHERE u.created_at BETWEEN :p1 AND :p2 OR u.deleted_at BETWEEN :p1 AND :p2;

-- name: general_099 :many
-- expect: NN NN
SELECT u.id, u.deleted_at FROM app.users u WHERE u.deleted_at BETWEEN :p1 AND :p2;

-- name: general_100 :many
-- expect: NN NN
SELECT u.id, u.deleted_at FROM app.users u WHERE NOT (u.deleted_at < :p1);

-- name: general_101 :many
-- expect: NN NN
SELECT a.id, a.zip FROM app.addresses a WHERE COALESCE(a.zip, '') <> '';

-- name: general_102 :many
-- expect: NN NN
SELECT a.id, a.city FROM app.addresses a WHERE a.city <> '';

-- name: general_103 :many
-- expect: NN NN
SELECT a.id, a.city FROM app.addresses a WHERE length(a.city) > 0;

-- name: general_104 :many
-- expect: NN ⊤
SELECT a.id, trim(a.city) AS city FROM app.addresses a;

-- name: general_105 :many
-- expect: NN NN
SELECT a.country, count(*) AS n FROM app.addresses a GROUP BY a.country ORDER BY n DESC;

-- name: general_106 :many
-- expect: NN NN NN
SELECT a.country, count(a.city) AS with_city, count(*) - count(a.city) AS without FROM app.addresses a GROUP BY a.country;

-- name: general_107 :many
-- expect: NN NN
SELECT au.id, au.name FROM app.active_users au WHERE au.name IS NOT NULL;

-- name: general_108 :many
-- expect: NN ⊤ ⊤
SELECT u.id, t.total, t.n FROM app.users u LEFT JOIN app.order_totals t ON t.user_id = u.id;

-- name: general_109 :many
-- expect: NN NN
SELECT t.user_id, t.n FROM app.order_totals t;

-- name: general_110 :many
-- expect: NN ⊤
SELECT u.id, 'admin' = ANY(u.tags) AS is_tagged FROM app.users u;

-- name: general_111 :many
-- expect: NN ⊤
SELECT u.id, :p1::text = ANY(u.tags) AS has_tag FROM app.users u WHERE u.tags IS NOT NULL;

-- name: general_112 :many
-- expect: NN ⊤
SELECT p.id, p.category = ANY(ARRAY['books', 'food']) AS known FROM app.products p;

-- name: general_113 :many
-- expect: NN NN
SELECT o.id, o.status <> ALL(ARRAY['refunded', 'new']) AS active FROM app.orders o;

-- name: general_114 :many
-- expect: NN
SELECT o.id FROM app.orders o WHERE o.status <> ALL(:p1::text[]);
