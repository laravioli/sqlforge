-- application queries, with the ideal answer per column

-- name: h14_000 :many
-- expect: NN NN ⊤
-- note: filter
SELECT u.id, u.email, u.name FROM app.users u WHERE u.deleted_at IS NULL;

-- name: h14_001 :many
-- expect: NN NN
-- note: join
SELECT o.id, u.email FROM app.orders o JOIN app.users u ON u.id = o.user_id;

-- name: h14_002 :many
-- expect: NN ⊤ ⊤
-- note: left join
SELECT u.id, o.id AS order_id, o.total FROM app.users u LEFT JOIN app.orders o ON o.user_id = u.id;

-- name: h14_003 :many
-- expect: NN NN
-- note: aggregate
SELECT u.id, count(o.id) AS n FROM app.users u LEFT JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: h14_004 :many
-- expect: NN ⊤
-- note: aggregate
SELECT u.id, max(o.created_at) AS last_order FROM app.users u LEFT JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: h14_005 :many
-- expect: NN NN ⊤
-- note: aggregate
SELECT o.user_id, max(o.created_at) AS last_order, sum(o.total) AS spent FROM app.orders o GROUP BY o.user_id;

-- name: h14_006 :many
-- expect: NN
-- note: aggregate
SELECT count(*) FROM app.orders;

-- name: h14_007 :many
-- expect: ⊤
-- note: aggregate
SELECT max(o.created_at) FROM app.orders o;

-- name: h14_008 :many
-- expect: NN NN
-- note: scalar subquery
SELECT u.id, (SELECT count(*) FROM app.orders o WHERE o.user_id = u.id) AS n_orders FROM app.users u;

-- name: h14_009 :many
-- expect: NN ⊤
-- note: scalar subquery
SELECT u.id, (SELECT max(o.created_at) FROM app.orders o WHERE o.user_id = u.id) AS last FROM app.users u;

-- name: h14_010 :many
-- expect: NN NN ⊤
-- note: left join
SELECT p.id, p.title, c.name AS category FROM app.products p LEFT JOIN app.categories c ON c.id = p.category_id;

-- name: h14_011 :many
-- expect: NN NN
-- note: coalesce
SELECT p.id, COALESCE(c.name, 'uncategorized') AS category FROM app.products p LEFT JOIN app.categories c ON c.id = p.category_id;

-- name: h14_012 :many
-- expect: NN
-- note: function
SELECT lower(u.email) AS email FROM app.users u;

-- name: h14_013 :many
-- expect: NN ⊤
-- note: function
SELECT u.id, upper(u.name) AS name FROM app.users u;

-- name: h14_014 :many
-- expect: NN NN
-- note: case
SELECT o.id, CASE WHEN o.shipped_at IS NULL THEN 'pending' ELSE 'shipped' END AS state FROM app.orders o;

-- name: h14_015 :many
-- expect: NN NN
-- note: filter
SELECT o.id, o.shipped_at - o.created_at AS delay FROM app.orders o WHERE o.shipped_at IS NOT NULL;

-- name: h14_016 :many
-- expect: NN NN
-- note: function
SELECT date_trunc('day', o.created_at) AS day, count(*) AS n FROM app.orders o GROUP BY 1;

-- name: h14_017 :many
-- expect: NN NN
-- note: aggregate
SELECT o.status, count(*) AS n FROM app.orders o WHERE o.created_at > now() - interval '7 days' GROUP BY o.status;

-- name: h14_018 :many
-- expect: NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, created_at) VALUES (1, 'paid', now())
-- note: in subquery
SELECT u.email FROM app.users u WHERE u.id IN (SELECT o.user_id FROM app.orders o WHERE o.status = 'paid');

-- name: h14_019 :many
-- expect: NN NN
-- note: like
SELECT u.id, u.name FROM app.users u WHERE u.name LIKE 'A%';

-- name: h14_020 :many
-- expect: NN ⊤
-- note: self join
SELECT u.id, m.email AS manager_email FROM app.users u LEFT JOIN app.users m ON m.id = u.manager_id;

-- name: h14_021 :many
-- expect: NN NN
-- note: self join
SELECT u.id, m.email AS manager_email FROM app.users u JOIN app.users m ON m.id = u.manager_id;

-- name: h14_022 :many
-- expect: NN NN NN
-- note: join
SELECT oi.order_id, p.title, oi.qty * oi.unit_price AS line_total FROM app.order_items oi JOIN app.products p ON p.id = oi.product_id;

-- name: h14_023 :many
-- expect: NN ⊤
-- note: aggregate
SELECT o.id, sum(oi.qty * oi.unit_price) AS computed FROM app.orders o LEFT JOIN app.order_items oi ON oi.order_id = o.id GROUP BY o.id;

-- name: h14_024 :many
-- expect: NN NN
-- note: coalesce
SELECT o.id, COALESCE(sum(oi.qty), 0) AS items FROM app.orders o LEFT JOIN app.order_items oi ON oi.order_id = o.id GROUP BY o.id;

-- name: h14_025 :many
-- expect: NN ⊤
-- note: aggregate
SELECT r.product_id, avg(r.rating) AS avg_rating FROM app.reviews r GROUP BY r.product_id;

-- name: h14_026 :many
-- expect: NN NN
-- note: aggregate
SELECT r.product_id, avg(r.rating) AS avg_rating FROM app.reviews r WHERE r.rating IS NOT NULL GROUP BY r.product_id;

-- name: h14_027 :many
-- expect: NN ⊤
-- note: scalar subquery
SELECT p.id, (SELECT avg(r.rating) FROM app.reviews r WHERE r.product_id = p.id) AS avg_rating FROM app.products p;

-- name: h14_028 :many
-- expect: NN NN
-- note: exists
SELECT u.id, EXISTS (SELECT 1 FROM app.orders o WHERE o.user_id = u.id) AS has_orders FROM app.users u;

-- name: h14_029 :many
-- expect: NN NN
-- note: is null
SELECT o.id, o.coupon IS NOT NULL AS used_coupon FROM app.orders o;

-- name: h14_030 :many
-- expect: NN ⊤
-- note: nullif
SELECT o.id, NULLIF(o.coupon, '') AS coupon FROM app.orders o;

-- name: h14_031 :many
-- expect: NN NN
-- note: cte
WITH recent AS (SELECT o.user_id, max(o.created_at) AS last FROM app.orders o GROUP BY o.user_id) SELECT u.email, r.last FROM app.users u JOIN recent r ON r.user_id = u.id;

-- name: h14_032 :many
-- expect: NN ⊤
-- note: cte
WITH recent AS (SELECT o.user_id, max(o.created_at) AS last FROM app.orders o GROUP BY o.user_id) SELECT u.email, r.last FROM app.users u LEFT JOIN recent r ON r.user_id = u.id;

-- name: h14_033 :many
-- expect: NN NN
-- note: filter
SELECT u.id, u.name FROM app.users u WHERE u.name IS NOT NULL AND u.deleted_at IS NULL ORDER BY u.name LIMIT 10;

-- name: h14_034 :many
-- expect: NN NN
-- note: filter
SELECT o.id, o.total FROM app.orders o WHERE o.total > 100;

-- name: h14_035 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, total, created_at) VALUES (1, 'vip', NULL, now())
-- note: filter
SELECT o.id, o.total FROM app.orders o WHERE o.total > 100 OR o.status = 'vip';

-- name: h14_036 :many
-- expect: NN NN
-- note: filter
SELECT u.id, u.name FROM app.users u WHERE COALESCE(u.name, '') <> '';

-- name: h14_037 :many
-- expect: NN NN
-- note: aggregate
SELECT u.id, string_agg(o.status, ',') AS statuses FROM app.users u JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: h14_038 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, created_at) VALUES (1, 'paid', now())
-- note: in list
SELECT o.id, o.status FROM app.orders o WHERE o.status IN ('paid', 'shipped');

-- name: h14_039 :many
-- expect: NN NN
-- note: in list
SELECT o.id, o.coupon FROM app.orders o WHERE o.coupon IN ('A', 'B');

-- name: h14_040 :many
-- expect: NN NN
-- note: any
SELECT o.id, o.coupon FROM app.orders o WHERE o.coupon = ANY (ARRAY['A', 'B']);

-- name: h14_041 :many
-- expect: NN ⊤
-- note: case
SELECT u.id, CASE WHEN u.deleted_at IS NOT NULL THEN 'deleted' WHEN u.name IS NULL THEN 'anonymous' END AS flag FROM app.users u;

-- name: h14_042 :many
-- expect: NN NN
-- note: case
SELECT u.id, CASE WHEN u.deleted_at IS NOT NULL THEN 'deleted' ELSE u.name END AS label FROM app.users u WHERE u.name IS NOT NULL;

-- name: h14_043 :many
-- expect: NN NN
-- note: function
SELECT o.id, extract(year FROM o.created_at) AS y FROM app.orders o;

-- name: h14_044 :many
-- expect: NN NN ⊤
-- note: self join
SELECT c.id, c.name, p.name AS parent FROM app.categories c LEFT JOIN app.categories p ON p.id = c.parent_id;

-- name: h14_045 :many
-- expect: NN ⊤
-- note: full join; orders.user_id is a NOT NULL foreign key to users: every order meets its user, so the join never pads the user side (corrected 2026-12-17, was ⊤ ⊤)
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'), (2, 'b@x'); INSERT INTO app.orders (user_id, status, created_at) VALUES (1, 'new', now())
SELECT u.id AS uid, o.id AS oid FROM app.users u FULL JOIN app.orders o ON o.user_id = u.id;

-- name: h14_046 :many
-- expect: NN ⊤
-- note: lateral
SELECT u.email, o.total FROM app.users u CROSS JOIN LATERAL (SELECT o.total FROM app.orders o WHERE o.user_id = u.id ORDER BY o.created_at DESC LIMIT 1) o;

-- name: h14_047 :many
-- expect: NN ⊤
-- note: lateral
SELECT u.email, o.created_at FROM app.users u LEFT JOIN LATERAL (SELECT o.created_at FROM app.orders o WHERE o.user_id = u.id ORDER BY o.created_at DESC LIMIT 1) o ON true;

-- name: h14_048 :many
-- expect: NN NN
-- note: lateral
SELECT u.email, o.created_at FROM app.users u JOIN LATERAL (SELECT o.created_at FROM app.orders o WHERE o.user_id = u.id ORDER BY 1 DESC LIMIT 1) o ON true;

-- name: h14_049 :many
-- expect: NN
-- note: union
SELECT p.id FROM app.products p WHERE p.discontinued_at IS NULL UNION SELECT oi.product_id FROM app.order_items oi;

-- name: h14_050 :many
-- expect: ⊤
-- note: union
SELECT u.name FROM app.users u UNION ALL SELECT p.title FROM app.products p;

-- name: h14_051 :many
-- expect: NN NN
-- note: is null
SELECT o.id, (o.total IS NULL) AS missing FROM app.orders o;

-- name: h14_052 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, total, created_at) VALUES (1, 'paid', 10, now())
-- note: aggregate
SELECT count(DISTINCT o.user_id) AS buyers, sum(o.total) AS revenue FROM app.orders o WHERE o.status = 'paid';

-- name: h14_053 :many
-- expect: NN NN
-- note: coalesce
SELECT u.id, COALESCE(u.name, u.email) AS display FROM app.users u;

-- name: h14_054 :many
-- expect: NN NN
-- note: function
SELECT u.id, concat(u.name, ' <', u.email, '>') AS label FROM app.users u;

-- name: h14_055 :many
-- expect: NN ⊤
-- note: concat
SELECT u.id, u.name || ' <' || u.email || '>' AS label FROM app.users u;

-- name: h14_056 :many
-- expect: NN NN
-- note: cast
SELECT o.id, o.created_at::date AS day FROM app.orders o;

-- name: h14_057 :many
-- expect: NN ⊤
-- note: scalar subquery
SELECT u.id, (SELECT o.total FROM app.orders o WHERE o.user_id = u.id ORDER BY o.created_at DESC LIMIT 1) AS last_total FROM app.users u;

-- name: h14_058 :many
-- expect: NN
-- note: exists
SELECT u.id FROM app.users u WHERE NOT EXISTS (SELECT 1 FROM app.orders o WHERE o.user_id = u.id);

-- name: h14_059 :many
-- expect: NN ⊤
-- note: not in
SELECT u.id, u.name FROM app.users u WHERE u.id NOT IN (SELECT o.user_id FROM app.orders o);

-- name: h14_060 :many
-- expect: NN NN ⊤
-- note: distinct on
SELECT DISTINCT ON (o.user_id) o.user_id, o.id, o.total FROM app.orders o ORDER BY o.user_id, o.created_at DESC;

-- name: h14_061 :many
-- expect: NN NN
-- note: filter agg
SELECT o.user_id, count(*) FILTER (WHERE o.status = 'paid') AS paid FROM app.orders o GROUP BY o.user_id;

-- name: h14_062 :many
-- expect: NN NN
-- note: window
SELECT u.id, row_number() OVER (ORDER BY u.created_at) AS rn FROM app.users u;

-- name: h14_063 :many
-- expect: NN ⊤ ⊤
-- note: window
SELECT o.id, o.total, sum(o.total) OVER (PARTITION BY o.user_id) AS user_total FROM app.orders o;

-- name: h14_064 :many
-- expect: NN NN
-- note: greatest
SELECT u.id, greatest(u.created_at, u.deleted_at) AS last_change FROM app.users u;

-- name: h14_065 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email, manager_id) VALUES (1, 'a@x', 1)
-- note: filter
SELECT u.id, u.manager_id FROM app.users u WHERE u.manager_id = u.id OR u.manager_id IS NULL;

-- name: h14_066 :many
-- expect: NN NN
-- note: between
SELECT o.id, o.total FROM app.orders o WHERE o.total BETWEEN 10 AND 100;

-- name: h14_067 :many
-- expect: NN ⊤ ⊤
-- note: left join
SELECT u.id, a.locality, a.zip FROM app.users u LEFT JOIN app.addresses a ON a.user_id = u.id AND a.is_primary;

-- name: h14_068 :many
-- expect: NN NN
-- note: left join
SELECT u.id, a.locality FROM app.users u LEFT JOIN app.addresses a ON a.user_id = u.id WHERE a.id IS NOT NULL;

-- name: h14_069 :many
-- expect: NN ⊤
-- note: left join
SELECT p.id, sum(oi.qty) AS sold FROM app.products p LEFT JOIN app.order_items oi ON oi.product_id = p.id GROUP BY p.id;

-- name: h14_070 :many
-- expect: NN NN
-- note: in subquery
SELECT p.id, p.title FROM app.products p WHERE p.category_id IN (SELECT c.id FROM app.categories c WHERE c.parent_id IS NULL);

-- name: h14_071 :many
-- expect: NN NN
-- note: filter
SELECT p.id, p.category_id FROM app.products p WHERE p.category_id = 3;

-- name: h14_072 :many
-- expect: NN NN
-- note: count subquery
SELECT c.id, (SELECT count(*) FROM app.products p WHERE p.category_id = c.id) AS n FROM app.categories c;
