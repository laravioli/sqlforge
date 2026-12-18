-- typical application queries

-- name: realistic_000 :many
-- expect: NN NN ⊤
SELECT u.id, u.email, u.name FROM app.users u WHERE u.id = :p1;

-- name: realistic_001 :many
-- expect: NN ⊤ ⊤
SELECT u.id, u.name, a.city FROM app.users u LEFT JOIN app.addresses a ON a.user_id = u.id AND a.is_default;

-- name: realistic_002 :many
-- expect: NN NN
SELECT u.id, a.city FROM app.users u LEFT JOIN app.addresses a ON a.user_id = u.id WHERE a.city IS NOT NULL;

-- name: realistic_003 :many
-- expect: NN NUL
SELECT u.id, o.id AS oid FROM app.users u LEFT JOIN app.orders o ON o.user_id = u.id WHERE o.id IS NULL;

-- name: realistic_004 :many
-- expect: NN ⊤ NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, total, created_at) VALUES (1, 'new', NULL, now())
-- witness_params: '{new}'
SELECT o.id, o.total, u.email FROM app.orders o JOIN app.users u ON u.id = o.user_id WHERE o.status = ANY(:p1::text[]);

-- name: realistic_005 :many
-- expect: NN NN NN
SELECT p.id, p.title, p.price FROM app.products p WHERE p.price BETWEEN :p1 AND :p2;

-- name: realistic_006 :many
-- expect: NN NN
SELECT p.id, p.price FROM app.products p WHERE p.price > 0 ORDER BY p.price;

-- name: realistic_007 :many
-- expect: NN NN
SELECT p.title, COALESCE(p.stock, 0) AS stock FROM app.products p;

-- name: realistic_008 :many
-- expect: NN NN
SELECT u.id, CASE WHEN u.deleted_at IS NULL THEN 'active' ELSE 'deleted' END AS state FROM app.users u;

-- name: realistic_009 :many
-- expect: NN NN
SELECT u.id, u.deleted_at IS NOT NULL AS deleted FROM app.users u;

-- name: realistic_010 :many
-- expect: NN NN
SELECT o.id, (SELECT count(*) FROM app.order_items i WHERE i.order_id = o.id) AS n_items FROM app.orders o;

-- name: realistic_011 :many
-- expect: NN NN
SELECT u.id, EXISTS (SELECT 1 FROM app.orders o WHERE o.user_id = u.id) AS has_orders FROM app.users u;

-- name: realistic_012 :many
-- expect: NN NN
SELECT u.id, u.id IN (SELECT o.user_id FROM app.orders o) AS has_orders FROM app.users u;

-- name: realistic_013 :many
-- expect: NN
SELECT u.name FROM app.users u WHERE u.name LIKE :p1;

-- name: realistic_014 :many
-- expect: NN
SELECT u.name FROM app.users u WHERE u.name ILIKE '%' || :p1 || '%';

-- name: realistic_015 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, created_at, shipped_at) VALUES (1, 'shipped', now(), '2024-01-01 10:00+00')
-- witness_params: '2023-01-01', '2025-01-01'
SELECT o.id, o.shipped_at FROM app.orders o WHERE o.shipped_at >= :p1 AND o.shipped_at < :p2;

-- name: realistic_016 :many
-- expect: NN NN
SELECT o.id, o.created_at FROM app.orders o WHERE (o.created_at, o.id) < (:p1, :p2) ORDER BY o.created_at DESC, o.id DESC LIMIT 20;

-- name: realistic_017 :many
-- expect: ⊤
SELECT o.coupon FROM app.orders o WHERE o.coupon IS DISTINCT FROM :p1;

-- name: realistic_018 :many
-- expect: NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, created_at, coupon) VALUES (1, 'new', now(), 'WELCOME')
SELECT o.coupon FROM app.orders o WHERE o.coupon IS NOT DISTINCT FROM 'WELCOME';

-- name: realistic_019 :many
-- expect: NN
-- witness: INSERT INTO app.reviews (product_id, rating) VALUES (1, 5)
SELECT r.rating FROM app.reviews r WHERE r.rating IN (4, 5);

-- name: realistic_020 :many
-- expect: NN
SELECT r.rating FROM app.reviews r WHERE r.rating NOT IN (1, 2);

-- name: realistic_021 :many
-- expect: ⊤ NN ⊤
SELECT p.category, count(*) AS n, avg(p.price) AS avg_price FROM app.products p GROUP BY p.category;

-- name: realistic_022 :many
-- expect: NN
SELECT p.category FROM app.products p WHERE p.category IS NOT NULL GROUP BY p.category;

-- name: realistic_023 :many
-- expect: NN ⊤
SELECT u.id, m.name AS manager_name FROM app.users u LEFT JOIN app.users m ON m.id = u.manager_id;

-- name: realistic_024 :many
-- expect: NN NN
SELECT u.id, m.email FROM app.users u JOIN app.users m ON m.id = u.manager_id;

-- name: realistic_025 :many
-- expect: NN NN
SELECT u.id, COALESCE(m.name, 'none') AS manager FROM app.users u LEFT JOIN app.users m ON m.id = u.manager_id;

-- name: realistic_026 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, total, created_at) VALUES (1, 'paid', NULL, now())
SELECT o.id, CASE o.status WHEN 'paid' THEN o.total ELSE 0 END AS paid_total FROM app.orders o;

-- name: realistic_027 :many
-- expect: NN ⊤
SELECT o.id, NULLIF(o.coupon, '') AS coupon FROM app.orders o;

-- name: realistic_028 :many
-- expect: NN NN
SELECT p.id, GREATEST(p.stock, 0) AS stock FROM app.products p;

-- name: realistic_029 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.addresses (user_id, city, zip, country) VALUES (1, NULL, '1', 'fr'), (1, 'Paris', '2', 'fr')
SELECT u.id, a.city FROM app.users u JOIN app.addresses a ON a.user_id = u.id WHERE a.zip ~ '^[0-9]+$';

-- name: realistic_030 :many
-- expect: NN ⊤
SELECT p.id, p.discontinued FROM app.products p WHERE NOT COALESCE(p.discontinued, false);

-- name: realistic_031 :many
-- expect: NN ⊤
SELECT p.id, p.discontinued FROM app.products p WHERE p.discontinued IS NOT TRUE;

-- name: realistic_032 :many
-- expect: NN NN
SELECT p.id, p.discontinued FROM app.products p WHERE p.discontinued;

-- name: realistic_033 :many
-- expect: NN NN
SELECT p.id, p.discontinued FROM app.products p WHERE p.discontinued IS FALSE;

-- name: realistic_034 :many
-- expect: NN NN
SELECT u.id, u.tags FROM app.users u WHERE :p1 = ANY(u.tags);

-- name: realistic_035 :many
-- expect: NN NN
SELECT u.id, u.tags FROM app.users u WHERE u.tags @> ARRAY[:p1::text];

-- name: realistic_036 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"theme": "dark"}')
SELECT u.id, u.settings FROM app.users u WHERE u.settings ? 'theme';

-- name: realistic_037 :many
-- expect: NN NN
SELECT o.id, i.qty * i.unit_price AS line_total FROM app.orders o JOIN app.order_items i ON i.order_id = o.id;

-- name: realistic_038 :many
-- expect: NN ⊤
SELECT o.id, sum(i.qty) AS qty FROM app.orders o LEFT JOIN app.order_items i ON i.order_id = o.id GROUP BY o.id;

-- name: realistic_039 :many
-- expect: NN
SELECT count(*) AS n FROM app.orders o WHERE o.status = 'paid';

-- name: realistic_040 :many
-- expect: ⊤
SELECT max(o.created_at) AS last FROM app.orders o WHERE o.user_id = :p1;

-- name: realistic_041 :many
-- expect: NN NN
SELECT u.id, u.email FROM app.users u WHERE u.deleted_at IS NULL AND (u.name ILIKE :p1 OR u.email ILIKE :p1);

-- name: realistic_042 :many
-- expect: NN NN
SELECT u.id, u.name FROM app.users u WHERE u.deleted_at IS NULL AND u.name ILIKE :p1;

-- name: realistic_043 :many
-- expect: NN ⊤
WITH recent AS (SELECT o.user_id, max(o.created_at) AS last FROM app.orders o GROUP BY o.user_id) SELECT u.id, r.last FROM app.users u LEFT JOIN recent r ON r.user_id = u.id;

-- name: realistic_044 :many
-- expect: NN NN
WITH recent AS (SELECT o.user_id, max(o.created_at) AS last FROM app.orders o GROUP BY o.user_id) SELECT u.id, r.last FROM app.users u JOIN recent r ON r.user_id = u.id WHERE r.last > :p1;

-- name: realistic_045 :many
-- expect: NN NN
SELECT u.id, x.n FROM app.users u LEFT JOIN LATERAL (SELECT count(*) AS n FROM app.orders o WHERE o.user_id = u.id) x ON true;

-- name: realistic_046 :many
-- expect: NN ⊤
SELECT u.id, x.last_order FROM app.users u LEFT JOIN LATERAL (SELECT o.created_at AS last_order FROM app.orders o WHERE o.user_id = u.id ORDER BY o.created_at DESC LIMIT 1) x ON true;

-- name: realistic_047 :many
-- expect: NN
SELECT u.id FROM app.users u WHERE u.id = ANY(:p1::bigint[]);

-- name: realistic_048 :many
-- expect: NN NN
SELECT u.id, u.name FROM app.users u WHERE u.name IS NOT NULL ORDER BY u.name;

-- name: realistic_049 :many
-- expect: NN NN
SELECT u.id, upper(u.name) AS uname FROM app.users u WHERE u.name IS NOT NULL;

-- name: realistic_050 :many
-- expect: NN ⊤ NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.addresses (user_id, city, country) VALUES (1, NULL, 'FR'), (1, 'Paris', 'FR')
SELECT u.email, a.city, a.country FROM app.users u LEFT JOIN app.addresses a ON a.user_id = u.id WHERE a.country = 'FR';

-- name: realistic_051 :many
-- expect: NN NN
SELECT o.id, o.shipped_at - o.created_at AS delay FROM app.orders o WHERE o.shipped_at IS NOT NULL;

-- name: realistic_052 :many
-- expect: NN ⊤
SELECT o.id, CASE WHEN o.total >= 100 THEN 'big' WHEN o.total < 100 THEN 'small' END AS size FROM app.orders o;

-- name: realistic_053 :many
-- expect: NN NN
SELECT o.id, CASE WHEN o.total >= 100 THEN 'big' WHEN o.total < 100 THEN 'small' END AS size FROM app.orders o WHERE o.total IS NOT NULL;

-- name: realistic_054 :many
-- expect: NN NN
SELECT p.id, CASE WHEN p.stock > 0 THEN true WHEN p.stock <= 0 THEN false END AS in_stock FROM app.products p WHERE p.stock IS NOT NULL;

-- name: realistic_055 :many
-- expect: NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, created_at) VALUES (1, 'paid', now())
SELECT u.id FROM app.users u WHERE EXISTS (SELECT 1 FROM app.orders o WHERE o.user_id = u.id AND o.status = 'paid');

-- name: realistic_056 :many
-- expect: NN NN
SELECT u.id, a.user_id FROM app.users u LEFT JOIN app.addresses a ON a.user_id = u.id WHERE EXISTS (SELECT 1 FROM app.orders o WHERE o.user_id = a.user_id);

-- name: realistic_057 :many
-- expect: NN ⊤ NN
SELECT r.product_id, avg(r.rating) AS avg_rating, count(r.rating) AS n FROM app.reviews r GROUP BY r.product_id;

-- name: realistic_058 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (id, user_id, status, created_at) VALUES (1, 1, 'paid', now()); INSERT INTO app.products (id, sku, title) VALUES (1, 's', 't'); INSERT INTO app.order_items (order_id, product_id, qty, unit_price) VALUES (1, 1, 11, 1)
SELECT p.id, p.title FROM app.products p WHERE p.id IN (SELECT i.product_id FROM app.order_items i WHERE i.qty > 10);

-- name: realistic_059 :many
-- expect: NN
SELECT p.id FROM app.products p WHERE p.id NOT IN (SELECT r.product_id FROM app.reviews r);

-- name: realistic_060 :many
-- expect: NN ⊤
SELECT p.id, p.price FROM app.products p WHERE p.price > ALL (SELECT i.unit_price FROM app.order_items i WHERE i.product_id = p.id);

-- name: realistic_061 :many
-- expect: NN ⊤
SELECT u.id, u.deleted_at FROM app.users u WHERE u.created_at > :p1 OR u.deleted_at > :p1;

-- name: realistic_062 :many
-- expect: NN NN
SELECT u.id, u.deleted_at FROM app.users u WHERE u.created_at > :p1 AND u.deleted_at > :p1;

-- name: realistic_063 :many
-- expect: NN NN
SELECT a.city, count(*) AS n FROM app.addresses a WHERE a.city IS NOT NULL GROUP BY a.city HAVING count(*) > 1;

-- name: realistic_064 :many
-- expect: NN
SELECT DISTINCT a.country FROM app.addresses a;

-- name: realistic_065 :many
-- expect: ⊤
SELECT a.city FROM app.addresses a UNION SELECT 'Paris';

-- name: realistic_066 :many
-- expect: NN
SELECT a.city FROM app.addresses a WHERE a.city IS NOT NULL UNION SELECT 'Paris';

-- name: realistic_067 :many
-- expect: NN NN NUL
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, created_at) VALUES (1, 'paid', now())
SELECT o.id, o.status, o.shipped_at FROM app.orders o WHERE o.status IN ('paid', 'shipped') AND o.shipped_at IS NULL;

-- name: realistic_068 :many
-- expect: NN NN
SELECT o.id, o.coupon FROM app.orders o WHERE o.coupon <> '';

-- name: realistic_069 :many
-- expect: NN NN
SELECT o.id, length(o.coupon) AS l FROM app.orders o WHERE o.coupon IS NOT NULL;

-- name: realistic_070 :many
-- expect: NN NN
SELECT p.id, p.price * 1.2 AS ttc FROM app.products p WHERE p.price IS NOT NULL;

-- name: realistic_071 :many
-- expect: NN ⊤
SELECT p.id, round(p.price, 2) AS price FROM app.products p;

-- name: realistic_072 :many
-- expect: NN ⊤
SELECT u.id, to_char(u.created_at, 'YYYY-MM') AS month FROM app.users u;

-- name: realistic_073 :many
-- expect: NN NN
SELECT u.id, jsonb_build_object('id', u.id, 'name', u.name) AS doc FROM app.users u WHERE u.name IS NOT NULL;

-- name: realistic_074 :many
-- expect: NN NN NN
SELECT u.id, u.name, to_jsonb(u) AS doc FROM app.users u WHERE u.name IS NOT NULL;

-- name: realistic_075 :many
-- expect: NN NN
SELECT u.id, coalesce(u.name, u.email) AS display FROM app.users u;

-- name: realistic_076 :many
-- expect: NN NN
SELECT o.id, o.shipped_at::date AS d FROM app.orders o WHERE o.shipped_at IS NOT NULL;

-- name: realistic_077 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"age": 20}')
SELECT u.id, (u.settings->>'age')::int AS age FROM app.users u WHERE (u.settings->>'age')::int > 18;

-- name: realistic_078 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"theme": "dark"}')
SELECT u.id, u.settings->>'theme' AS theme FROM app.users u WHERE u.settings->>'theme' IS NOT NULL;

-- name: realistic_079 :many
-- expect: NN NN
SELECT u.id, u.name FROM app.users u WHERE u.name <> '';

-- name: realistic_080 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, total, created_at) VALUES (1, 'paid', 10, now())
-- witness_params: 5
SELECT o.id, o.total FROM app.orders o JOIN app.users u ON u.id = o.user_id AND u.deleted_at IS NULL WHERE o.total > :p1;

-- name: realistic_081 :many
-- expect: NN NN
SELECT o.user_id, o.total FROM app.orders o WHERE o.total = (SELECT max(o2.total) FROM app.orders o2 WHERE o2.user_id = o.user_id);

-- name: realistic_082 :many
-- expect: NN NN
SELECT i.order_id, i.note FROM app.order_items i WHERE i.note IS NOT NULL AND i.note <> '';

-- name: realistic_083 :many
-- expect: NN NN
SELECT p.id, CASE WHEN p.price IS NULL THEN 0 ELSE p.price END AS price FROM app.products p;

-- name: realistic_084 :many
-- expect: NN ⊤
SELECT p.id, CASE WHEN p.price IS NOT NULL THEN p.price END AS price FROM app.products p;

-- name: realistic_085 :many
-- expect: NN NN
SELECT u.id, a.city FROM app.users u LEFT JOIN app.addresses a ON a.user_id = u.id WHERE a IS NOT NULL;

-- name: realistic_086 :many
-- expect: NN NUL
SELECT u.id, a.id AS aid FROM app.users u LEFT JOIN app.addresses a ON a.user_id = u.id WHERE a IS NULL;

-- name: realistic_087 :many
-- expect: NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, total, created_at) VALUES (1, 'paid', 10, now())
SELECT o.id FROM app.orders o WHERE o.status = 'paid' AND o.total > 0 AND o.coupon IS NULL;

-- name: realistic_088 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email, manager_id) VALUES (1, 'a@x', 1)
SELECT u.id, u.manager_id FROM app.users u WHERE u.manager_id = u.id;

-- name: realistic_089 :many
-- expect: NN NN
SELECT u.id, u.name FROM app.users u WHERE (u.name, u.id) > (:p1, :p2) ORDER BY u.name, u.id LIMIT 10;

-- name: realistic_090 :many
-- expect: NN NN
SELECT p.id, p.stock FROM app.products p WHERE p.stock BETWEEN 1 AND 10;

-- name: realistic_091 :many
-- expect: NN ⊤
SELECT p.id, p.category FROM app.products p WHERE p.category = :p1 OR :p1 IS NULL;

-- name: realistic_092 :many
-- expect: NN NN
SELECT p.id, p.category FROM app.products p WHERE p.category = COALESCE(:p1, p.category);

-- name: realistic_093 :many
-- expect: NN NN
SELECT u.id, u.name FROM app.users u WHERE lower(u.name) = lower(:p1);

-- name: realistic_094 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.addresses (user_id, city, country) VALUES (1, 'Paris', 'FR')
SELECT a.user_id, a.city FROM app.addresses a WHERE a.city IN (SELECT a2.city FROM app.addresses a2 WHERE a2.country = 'FR');

-- name: realistic_095 :many
-- expect: NN NN
-- witness: INSERT INTO app.reviews (product_id, rating, body) VALUES (1, 5, 'a review longer than twenty characters')
SELECT r.id, r.body FROM app.reviews r WHERE r.rating >= 4 AND length(r.body) > 20;

-- name: realistic_096 :many
-- expect: NN ⊤
SELECT u.id, (SELECT a.city FROM app.addresses a WHERE a.user_id = u.id AND a.is_default LIMIT 1) AS city FROM app.users u;

-- name: realistic_097 :many
-- expect: NN NN
SELECT u.id, (SELECT count(*) FROM app.orders o WHERE o.user_id = u.id) > 0 AS active FROM app.users u;

-- name: realistic_098 :many
-- expect: NN NN
SELECT u.id, CASE WHEN u.is_admin THEN 'admin' ELSE 'user' END AS role FROM app.users u;

-- name: realistic_099 :many
-- expect: NN NN
SELECT u.id, u.is_admin AND u.deleted_at IS NULL AS active_admin FROM app.users u;

-- name: realistic_100 :many
-- expect: NN NN
SELECT o.id, o.total FROM app.orders o WHERE o.total IS NOT NULL AND o.total > (SELECT avg(o2.total) FROM app.orders o2);

-- name: realistic_101 :many
-- expect: NN NN
SELECT o.id, o.coupon FROM app.orders o WHERE o.coupon = :p1 AND o.coupon IS NOT NULL;

-- name: realistic_102 :many
-- expect: NN ⊤
SELECT o.id, o.coupon FROM app.orders o WHERE CASE WHEN :p1::boolean THEN o.coupon IS NOT NULL ELSE true END;

-- name: realistic_103 :many
-- expect: NN NN
SELECT o.id, COALESCE(o.shipped_at, o.created_at) AS d FROM app.orders o;

-- name: realistic_104 :many
-- expect: NN ⊤ ⊤
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.addresses (user_id, city, zip, country) VALUES (1, 'Paris', '75001', 'FR')
SELECT u.id, a.city, a.zip FROM app.users u LEFT JOIN app.addresses a ON a.user_id = u.id AND a.city = 'Paris';

-- name: realistic_105 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.addresses (user_id, city, country) VALUES (1, 'Paris', 'FR')
SELECT u.id, a.city FROM app.users u LEFT JOIN app.addresses a ON a.user_id = u.id AND a.city = 'Paris' WHERE a.id IS NOT NULL;

-- name: realistic_106 :many
-- expect: NN
SELECT u.id FROM app.users u WHERE u.id NOT IN (SELECT o.user_id FROM app.orders o WHERE o.status = 'refunded');

-- name: realistic_107 :many
-- expect: NN NN
SELECT o.id, o.total FROM app.orders o WHERE o.total NOT BETWEEN 10 AND 20;

-- name: realistic_108 :many
-- expect: NN NN
SELECT p.id, p.stock FROM app.products p WHERE NOT (p.stock IS NULL OR p.stock = 0);

-- name: realistic_109 :many
-- expect: NN ⊤
SELECT p.id, p.stock FROM app.products p WHERE p.stock IS NOT NULL OR p.discontinued;
