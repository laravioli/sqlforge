-- application queries on functions, aggregates and GROUP BY

-- name: funcs_000 :many
-- expect: NN NN
SELECT u.id, lower(u.email) AS email FROM app.users u;

-- name: funcs_001 :many
-- expect: NN ⊤
SELECT u.id, upper(u.name) AS name FROM app.users u;

-- name: funcs_002 :many
-- expect: NN NN
SELECT u.id, length(u.email) AS n FROM app.users u;

-- name: funcs_003 :many
-- expect: NN ⊤
SELECT u.id, char_length(u.name) AS n FROM app.users u;

-- name: funcs_004 :many
-- expect: NN ⊤
SELECT u.id, trim(u.name) AS name FROM app.users u;

-- name: funcs_005 :many
-- expect: NN NN
SELECT u.id, coalesce(trim(u.name), '') AS name FROM app.users u;

-- name: funcs_006 :many
-- expect: NN ⊤
SELECT u.id, nullif(trim(u.name), '') AS name FROM app.users u;

-- name: funcs_007 :many
-- expect: NN NN
SELECT u.id, initcap(u.name) AS name FROM app.users u WHERE u.name IS NOT NULL;

-- name: funcs_008 :many
-- expect: NN NN
SELECT u.id, split_part(u.email, '@', 2) AS domain FROM app.users u;

-- name: funcs_009 :many
-- expect: NN NN NN
SELECT u.id, left(u.email, 3) AS head, right(u.email, 3) AS tail FROM app.users u;

-- name: funcs_010 :many
-- expect: NN NN
SELECT u.id, replace(u.email, '@', ' at ') AS email FROM app.users u;

-- name: funcs_011 :many
-- expect: NN NN
SELECT u.id, regexp_replace(u.email, '@.*$', '') AS login FROM app.users u;

-- name: funcs_012 :many
-- expect: NN NN
SELECT u.id, md5(u.email) AS hash FROM app.users u;

-- name: funcs_013 :many
-- expect: NN NN
SELECT u.id, position('@' IN u.email) AS at FROM app.users u;

-- name: funcs_014 :many
-- expect: NN NN
SELECT u.id, strpos(u.email, '@') AS at FROM app.users u;

-- name: funcs_015 :many
-- expect: NN NN
SELECT p.id, substr(p.sku, 1, 3) AS prefix FROM app.products p;

-- name: funcs_016 :many
-- expect: NN NN
SELECT p.id, substring(p.title FROM 1 FOR 10) AS short FROM app.products p;

-- name: funcs_017 :many
-- expect: NN NN
SELECT p.id, lpad(p.sku, 8, '0') AS code FROM app.products p;

-- name: funcs_018 :many
-- expect: NN NN
SELECT u.id, concat(u.name, ' <', u.email, '>') AS label FROM app.users u;

-- name: funcs_019 :many
-- expect: NN NN
SELECT u.id, concat_ws(' ', u.name, u.email) AS label FROM app.users u;

-- name: funcs_020 :many
-- expect: NN NN
SELECT p.id, format('%s (%s)', p.title, p.category) AS label FROM app.products p;

-- name: funcs_021 :many
-- expect: NN ⊤
SELECT u.id, u.name || ' <' || u.email || '>' AS label FROM app.users u;

-- name: funcs_022 :many
-- expect: NN ⊤
SELECT p.id, abs(p.stock) AS stock FROM app.products p;

-- name: funcs_023 :many
-- expect: NN NN
SELECT p.id, abs(coalesce(p.stock, 0)) AS stock FROM app.products p;

-- name: funcs_024 :many
-- expect: NN ⊤
SELECT p.id, round(p.price, 1) AS price FROM app.products p;

-- name: funcs_025 :many
-- expect: NN NN
SELECT p.id, round(p.price, 1) AS price FROM app.products p WHERE p.price IS NOT NULL;

-- name: funcs_026 :many
-- expect: NN NN NN
SELECT p.id, ceil(p.price) AS up, floor(p.price) AS down FROM app.products p WHERE p.price > 0;

-- name: funcs_027 :many
-- expect: NN NN
SELECT p.id, greatest(p.stock, 0) AS stock FROM app.products p;

-- name: funcs_028 :many
-- expect: NN NN
SELECT p.id, least(p.price, 100) AS capped FROM app.products p;

-- name: funcs_029 :many
-- expect: NN NN
SELECT o.id, date_trunc('month', o.created_at) AS month FROM app.orders o;

-- name: funcs_030 :many
-- expect: NN ⊤
SELECT o.id, date_trunc('day', o.shipped_at) AS day FROM app.orders o;

-- name: funcs_031 :many
-- expect: NN NN
SELECT o.id, extract(year FROM o.created_at) AS y FROM app.orders o;

-- name: funcs_032 :many
-- expect: NN ⊤
SELECT o.id, extract(month FROM o.created_at) AS m FROM app.orders o;

-- name: funcs_033 :many
-- expect: NN NN
SELECT o.id, age(now(), o.created_at) AS age FROM app.orders o;

-- name: funcs_034 :many
-- expect: NN NN
SELECT o.id, o.created_at AT TIME ZONE 'UTC' AS created_utc FROM app.orders o;

-- name: funcs_035 :many
-- expect: NN NN
SELECT o.id, coalesce(o.shipped_at, now()) AS until FROM app.orders o;

-- name: funcs_036 :many
-- expect: NN NN
SELECT u.id, jsonb_build_object('id', u.id, 'name', u.name) AS doc FROM app.users u;

-- name: funcs_037 :many
-- expect: NN NN
SELECT u.id, json_build_array(u.id, u.name) AS doc FROM app.users u;

-- name: funcs_038 :many
-- expect: NN ⊤
SELECT u.id, to_jsonb(u.tags) AS tags FROM app.users u;

-- name: funcs_039 :many
-- expect: NN NN
SELECT u.id, row_to_json(u) AS doc FROM app.users u;

-- name: funcs_040 :many
-- expect: NN ⊤
SELECT u.id, cardinality(u.tags) AS n FROM app.users u;

-- name: funcs_041 :many
-- expect: NN NN
SELECT u.id, cardinality(coalesce(u.tags, '{}')) AS n FROM app.users u;

-- name: funcs_042 :many
-- expect: NN ⊤
SELECT u.id, array_length(u.tags, 1) AS n FROM app.users u WHERE u.tags IS NOT NULL;

-- name: funcs_043 :many
-- expect: NN ⊤
SELECT u.id, array_to_string(u.tags, ',') AS tags FROM app.users u;

-- name: funcs_044 :many
-- expect: NN NN
SELECT u.id, array_to_string(u.tags, ',') AS tags FROM app.users u WHERE u.tags IS NOT NULL;

-- name: funcs_045 :many
-- expect: NN NN
SELECT p.id, string_to_array(p.sku, 'u') AS parts FROM app.products p;

-- name: funcs_046 :many
-- expect: NN NN
SELECT u.id, array_append(u.tags, 'seen') AS tags FROM app.users u;

-- name: funcs_047 :many
-- expect: NN NN
SELECT u.id, array_cat(u.tags, ARRAY['x']) AS tags FROM app.users u;

-- name: funcs_048 :many
-- expect: NN ⊤
SELECT u.id, array_remove(u.tags, NULL) AS tags FROM app.users u;

-- name: funcs_049 :many
-- expect: NN NN NN
SELECT gen_random_uuid() AS id, random() AS r, now() AS at;

-- name: funcs_050 :many
-- expect: NN NN
SELECT u.id, num_nulls(u.name, u.deleted_at) AS missing FROM app.users u;

-- name: funcs_051 :many
-- expect: NN NN
SELECT u.id, pg_typeof(u.name)::text AS t FROM app.users u;

-- name: funcs_052 :many
-- expect: NN NN
SELECT u.id, lower(u.name) AS name FROM app.users u WHERE lower(u.name) LIKE 'a%';

-- name: funcs_053 :many
-- expect: NN NN
SELECT u.id, trim(u.name) AS name FROM app.users u WHERE trim(u.name) <> '';

-- name: funcs_054 :many
-- expect: NN NN
SELECT u.id, u.name FROM app.users u WHERE length(u.name) > 2;

-- name: funcs_055 :many
-- expect: NN NN
SELECT u.id, u.name FROM app.users u WHERE lower(u.name) = lower(:p1::text);

-- name: funcs_056 :many
-- expect: NN NN
SELECT u.id, u.name FROM app.users u WHERE upper(u.name) IS NOT NULL;

-- name: funcs_057 :many
-- expect: NN NN
SELECT p.id, p.price FROM app.products p WHERE round(p.price) >= 10;

-- name: funcs_058 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'admin@x')
SELECT u.id, u.email FROM app.users u WHERE u.email ~ '^admin@';

-- name: funcs_059 :many
-- expect: NN NN
SELECT u.id, u.settings FROM app.users u WHERE jsonb_typeof(u.settings) = 'object';

-- name: funcs_060 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"theme": "dark"}')
SELECT u.id, u.settings ->> 'theme' AS theme FROM app.users u;

-- name: funcs_061 :many
-- expect: NN NN
SELECT u.id, coalesce(u.settings ->> 'theme', 'light') AS theme FROM app.users u;

-- name: funcs_062 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"theme": "dark"}')
SELECT u.id, u.settings ->> 'theme' AS theme FROM app.users u WHERE u.settings ->> 'theme' IS NOT NULL;

-- name: funcs_063 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"age": 31}')
-- note: JSON: ->> 'age' = '31' sets the key, so -> 'age' is set too; the engine reads no JSON facts
SELECT u.id, u.settings -> 'age' AS age FROM app.users u WHERE u.settings ->> 'age' = '31';

-- name: funcs_064 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"age": null}'), (2, 'b@x', '{"age": 3}')
SELECT u.id, (u.settings ->> 'age')::int AS age FROM app.users u WHERE u.settings ? 'age';

-- name: funcs_065 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"theme": "dark"}')
SELECT u.id, u.settings #>> '{theme}' AS theme FROM app.users u;

-- name: funcs_066 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"theme": "dark"}')
SELECT u.id, u.settings FROM app.users u WHERE u.settings ->> 'theme' = 'dark';

-- name: funcs_067 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"items": [1]}')
SELECT e.id, e.payload -> 'items' AS items FROM app.events e WHERE e.payload IS NOT NULL;

-- name: funcs_068 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"items": [1]}'), ('k', now(), '["items"]')
-- note: ? 'items' is true for a JSON array holding the string "items" too, where -> 'items' is NULL (corrected 2026-12-23, was NN NN)
SELECT e.id, jsonb_array_length(e.payload -> 'items') AS n FROM app.events e WHERE e.payload ? 'items';

-- name: funcs_069 :many
-- expect: NN NN ⊤
SELECT count(*) AS n, count(u.name) AS named, max(u.created_at) AS last FROM app.users u;

-- name: funcs_070 :many
-- expect: ⊤
SELECT sum(oi.qty) AS units FROM app.order_items oi WHERE oi.order_id = :p1::bigint;

-- name: funcs_071 :many
-- expect: NN
SELECT coalesce(sum(oi.qty), 0) AS units FROM app.order_items oi WHERE oi.order_id = :p1::bigint;

-- name: funcs_072 :many
-- expect: NN
SELECT count(*) AS n FROM app.orders o WHERE o.status = 'paid' AND o.total > 100;

-- name: funcs_073 :many
-- expect: NN NN
SELECT count(*) FILTER (WHERE u.is_admin) AS admins, count(*) AS users FROM app.users u;

-- name: funcs_074 :many
-- expect: ⊤ ⊤
SELECT avg(r.rating) AS rating, min(r.rating) AS worst FROM app.reviews r WHERE r.product_id = :p1::bigint;

-- name: funcs_075 :many
-- expect: ⊤
SELECT array_agg(u.id ORDER BY u.id) AS ids FROM app.users u WHERE u.is_admin;

-- name: funcs_076 :many
-- expect: NN
SELECT coalesce(array_agg(u.id), '{}') AS ids FROM app.users u WHERE u.is_admin;

-- name: funcs_077 :many
-- expect: NN
SELECT coalesce(json_agg(o.id), '[]') AS ids FROM app.orders o WHERE o.user_id = :p1::bigint;

-- name: funcs_078 :many
-- expect: ⊤
SELECT bool_or(u.is_admin) AS any_admin FROM app.users u;

-- name: funcs_079 :many
-- expect: NN ⊤
SELECT count(DISTINCT o.user_id) AS buyers, max(o.total) AS top FROM app.orders o;

-- name: funcs_080 :many
-- expect: ⊤
SELECT max(o.created_at) AS last FROM app.orders o WHERE o.created_at IS NOT NULL;

-- name: funcs_081 :many
-- expect: NN NN
SELECT count(*) AS n, max(o.id) AS top FROM app.orders o HAVING count(*) > 0;

-- name: funcs_082 :many
-- expect: NN NN ⊤ NN
SELECT o.user_id, count(*) AS n, sum(o.total) AS spent, max(o.created_at) AS last FROM app.orders o GROUP BY o.user_id;

-- name: funcs_083 :many
-- expect: NN NN
SELECT o.status, count(*) AS n FROM app.orders o GROUP BY o.status ORDER BY count(*) DESC LIMIT 5;

-- name: funcs_084 :many
-- expect: ⊤ NN
SELECT o.coupon, count(*) AS n FROM app.orders o GROUP BY o.coupon;

-- name: funcs_085 :many
-- expect: NN NN
SELECT o.user_id, array_agg(o.id ORDER BY o.created_at) AS ids FROM app.orders o GROUP BY o.user_id;

-- name: funcs_086 :many
-- expect: NN NN NN
SELECT o.user_id, json_agg(o.status) AS statuses, jsonb_agg(o.coupon) AS coupons FROM app.orders o GROUP BY o.user_id;

-- name: funcs_087 :many
-- expect: NN NN
SELECT o.user_id, string_agg(o.status, ', ' ORDER BY o.status) AS statuses FROM app.orders o GROUP BY o.user_id;

-- name: funcs_088 :many
-- expect: NN ⊤
SELECT o.user_id, string_agg(o.coupon, ', ') AS coupons FROM app.orders o GROUP BY o.user_id;

-- name: funcs_089 :many
-- expect: NN NN
SELECT o.user_id, bool_or(o.coupon IS NOT NULL) AS used_coupon FROM app.orders o GROUP BY o.user_id;

-- name: funcs_090 :many
-- expect: NN ⊤
SELECT o.user_id, bool_and(o.total > 0) AS all_paid FROM app.orders o GROUP BY o.user_id;

-- name: funcs_091 :many
-- expect: NN NN NN
SELECT oi.order_id, sum(oi.qty * oi.unit_price) AS amount, count(*) AS lines FROM app.order_items oi GROUP BY oi.order_id;

-- name: funcs_092 :many
-- expect: NN NN ⊤
SELECT oi.order_id, sum(oi.qty) AS units, min(oi.note) AS note FROM app.order_items oi GROUP BY oi.order_id;

-- name: funcs_093 :many
-- expect: NN ⊤ NN
SELECT r.product_id, avg(r.rating) AS rating, count(r.rating) AS rated FROM app.reviews r GROUP BY r.product_id;

-- name: funcs_094 :many
-- expect: NN NN
SELECT r.product_id, round(avg(r.rating), 1) AS rating FROM app.reviews r WHERE r.rating IS NOT NULL GROUP BY r.product_id;

-- name: funcs_095 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, total, created_at) VALUES (1, 'paid', 10, now())
SELECT o.user_id, max(o.total) FILTER (WHERE o.status = 'paid') AS best_paid FROM app.orders o GROUP BY o.user_id;

-- name: funcs_096 :many
-- expect: NN NN
SELECT o.user_id, count(*) FILTER (WHERE o.status = 'paid') AS paid FROM app.orders o GROUP BY o.user_id;

-- name: funcs_097 :many
-- expect: NN ⊤
SELECT o.user_id, array_agg(o.id) FILTER (WHERE o.coupon IS NOT NULL) AS with_coupon FROM app.orders o GROUP BY o.user_id;

-- name: funcs_098 :many
-- expect: NN NN
SELECT o.user_id, coalesce(array_agg(o.id) FILTER (WHERE o.coupon IS NOT NULL), '{}') AS with_coupon FROM app.orders o GROUP BY o.user_id;

-- name: funcs_099 :many
-- expect: NN ⊤
SELECT o.user_id, percentile_cont(0.5) WITHIN GROUP (ORDER BY o.total) AS median FROM app.orders o GROUP BY o.user_id;

-- name: funcs_100 :many
-- expect: ⊤ NN
SELECT p.category, mode() WITHIN GROUP (ORDER BY p.title) AS common FROM app.products p GROUP BY p.category;

-- name: funcs_101 :many
-- expect: NN NN
SELECT o.user_id, max(o.shipped_at) AS last_shipped FROM app.orders o GROUP BY o.user_id HAVING max(o.shipped_at) IS NOT NULL;

-- name: funcs_102 :many
-- expect: NN NN
SELECT o.user_id, sum(o.total) AS spent FROM app.orders o GROUP BY o.user_id HAVING sum(o.total) > 100;

-- name: funcs_103 :many
-- expect: NN NN
SELECT o.user_id, count(*) AS n FROM app.orders o GROUP BY o.user_id HAVING count(*) > 1;

-- name: funcs_104 :many
-- expect: NN NN
SELECT u.id, count(o.id) AS orders FROM app.users u LEFT JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: funcs_105 :many
-- expect: NN NN ⊤
SELECT u.id, u.email, max(o.created_at) AS last_order FROM app.users u LEFT JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: funcs_106 :many
-- expect: NN NN
SELECT u.id, coalesce(sum(o.total), 0) AS spent FROM app.users u LEFT JOIN app.orders o ON o.user_id = u.id GROUP BY u.id;

-- name: funcs_107 :many
-- expect: NN NN
SELECT date_trunc('day', o.created_at) AS day, count(*) AS n FROM app.orders o GROUP BY 1 ORDER BY 1;

-- name: funcs_108 :many
-- expect: NN ⊤
SELECT o.created_at::date AS day, sum(o.total) AS total FROM app.orders o GROUP BY o.created_at::date;

-- name: funcs_109 :many
-- expect: NN NN
SELECT lower(u.email) AS email, count(*) AS n FROM app.users u GROUP BY lower(u.email);

-- name: funcs_110 :many
-- expect: NN NN
SELECT a.country, count(DISTINCT a.user_id) AS users FROM app.addresses a GROUP BY a.country;

-- name: funcs_111 :many
-- expect: NN NN
SELECT a.city, count(*) AS n FROM app.addresses a WHERE a.city IS NOT NULL GROUP BY a.city;

-- name: funcs_112 :many
-- expect: ⊤ ⊤ ⊤
SELECT p.category, min(p.price) AS cheapest, max(p.stock) AS most FROM app.products p GROUP BY p.category;

-- name: funcs_113 :many
-- expect: NN NN
SELECT t.user_id, t.n FROM (SELECT o.user_id, count(*) AS n FROM app.orders o GROUP BY o.user_id) t WHERE t.n > 1;

-- name: funcs_114 :many
-- expect: NN ⊤
WITH s AS (SELECT o.user_id, sum(o.total) AS spent FROM app.orders o GROUP BY o.user_id) SELECT u.id, s.spent FROM app.users u LEFT JOIN s ON s.user_id = u.id;

-- name: funcs_115 :many
-- expect: NN NN
WITH s AS (SELECT o.user_id, count(*) AS n FROM app.orders o GROUP BY o.user_id) SELECT u.id, coalesce(s.n, 0) AS n FROM app.users u LEFT JOIN s ON s.user_id = u.id;

-- name: funcs_116 :many
-- expect: NN ⊤ NN
SELECT ot.user_id, ot.total, ot.n FROM app.order_totals ot;

-- name: funcs_117 :many
-- expect: NN NN
SELECT u.id, (SELECT count(*) FROM app.orders o WHERE o.user_id = u.id) AS orders FROM app.users u;

-- name: funcs_118 :many
-- expect: NN ⊤
SELECT u.id, (SELECT max(o.created_at) FROM app.orders o WHERE o.user_id = u.id) AS last FROM app.users u;

-- name: funcs_119 :many
-- expect: NN NN
SELECT u.id, (SELECT coalesce(sum(o.total), 0) FROM app.orders o WHERE o.user_id = u.id) AS spent FROM app.users u;

-- name: funcs_120 :many
-- expect: NN NN
SELECT u.id, (SELECT count(*) FROM app.orders o WHERE o.user_id = u.id) > 0 AS has_orders FROM app.users u;

-- name: funcs_121 :many
-- expect: NN ⊤
SELECT u.id, (SELECT array_agg(o.id) FROM app.orders o WHERE o.user_id = u.id) AS ids FROM app.users u;

-- name: funcs_122 :many
-- expect: NN ⊤
SELECT u.id, (SELECT json_agg(o) FROM app.orders o WHERE o.user_id = u.id) AS orders FROM app.users u;

-- name: funcs_123 :many
-- expect: NN ⊤
SELECT p.id, (SELECT round(avg(r.rating), 1) FROM app.reviews r WHERE r.product_id = p.id) AS rating FROM app.products p;

-- name: funcs_124 :many
-- expect: NN NN
SELECT u.id, c.n FROM app.users u CROSS JOIN LATERAL (SELECT count(*) AS n FROM app.orders o WHERE o.user_id = u.id) c;

-- name: funcs_125 :many
-- expect: NN NN
SELECT u.id, c.n FROM app.users u LEFT JOIN LATERAL (SELECT count(*) AS n FROM app.orders o WHERE o.user_id = u.id) c ON true;

-- name: funcs_126 :many
-- expect: NN NN
SELECT (SELECT count(*) FROM app.users) AS users, (SELECT count(*) FROM app.orders) AS orders;

-- name: funcs_127 :many
-- expect: ⊤
-- witness:
-- witness_params: '{NULL}'
SELECT x.id FROM unnest(:p1::bigint[]) AS x(id);

-- name: funcs_128 :many
-- expect: NN NN
SELECT u.id, u.email FROM app.users u WHERE u.id IN (SELECT unnest(:p1::bigint[]));

-- name: funcs_129 :many
-- expect: NN NN
SELECT u.id, u.email FROM unnest(:p1::bigint[]) AS x(id) JOIN app.users u ON u.id = x.id;

-- name: funcs_130 :many
-- expect: NN ⊤
SELECT u.id, t.tag FROM app.users u CROSS JOIN LATERAL unnest(u.tags) AS t(tag);

-- name: funcs_131 :many
-- expect: NN ⊤
SELECT u.id, tag FROM app.users u, unnest(u.tags) AS tag;

-- name: funcs_132 :many
-- expect: NN NN
SELECT u.id, u.tags FROM app.users u, unnest(u.tags) AS tag WHERE tag = 'a';

-- name: funcs_133 :many
-- expect: NN ⊤ NN
SELECT u.id, t.tag, t.n FROM app.users u CROSS JOIN LATERAL unnest(u.tags) WITH ORDINALITY AS t(tag, n);

-- name: funcs_134 :many
-- expect: NN ⊤
SELECT u.id, t.tag FROM app.users u LEFT JOIN LATERAL unnest(u.tags) AS t(tag) ON true;

-- name: funcs_135 :many
-- expect: NN NUL
SELECT u.id, t.tag FROM app.users u LEFT JOIN LATERAL unnest(u.tags) AS t(tag) ON true WHERE t.tag IS NULL;

-- name: funcs_136 :many
-- expect: NN
SELECT d::date AS day FROM generate_series('2026-01-01'::date, '2026-01-07'::date, '1 day'::interval) AS d;

-- name: funcs_137 :many
-- expect: NN NN
SELECT d.day::date AS day, count(o.id) AS n FROM generate_series('2026-10-01'::timestamptz, '2026-10-24'::timestamptz, '1 day'::interval) AS d(day) LEFT JOIN app.orders o ON o.created_at::date = d.day::date GROUP BY d.day;

-- name: funcs_138 :many
-- expect: NN
SELECT g.n FROM generate_series(1, :p1::int) AS g(n);

-- name: funcs_139 :many
-- expect: NN NN
SELECT g, ordinality FROM generate_series(10, 12) WITH ORDINALITY AS g;

-- name: funcs_140 :many
-- expect: NN NN NN
SELECT u.id, e.key, e.value FROM app.users u, jsonb_each(u.settings) AS e;

-- name: funcs_141 :many
-- expect: NN NN ⊤
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"a": null}')
SELECT u.id, e.key, e.value FROM app.users u CROSS JOIN LATERAL jsonb_each_text(u.settings) AS e;

-- name: funcs_142 :many
-- expect: NN NN
SELECT u.id, k FROM app.users u, jsonb_object_keys(u.settings) AS k;

-- name: funcs_143 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"theme": "dark"}')
SELECT u.id, u.settings FROM app.users u, jsonb_object_keys(u.settings) AS k WHERE k = 'theme';

-- name: funcs_144 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"items": [1]}')
SELECT e.id, item FROM app.events e, jsonb_array_elements(e.payload -> 'items') AS item;

-- name: funcs_145 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"items": [{"sku": "a"}, {}]}')
SELECT e.id, item ->> 'sku' AS sku FROM app.events e, jsonb_array_elements(e.payload -> 'items') AS item;

-- name: funcs_146 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"items": [{"sku": "a"}, {}]}')
SELECT e.id, item.value ->> 'sku' AS sku FROM app.events e CROSS JOIN LATERAL jsonb_array_elements(e.payload -> 'items') AS item;

-- name: funcs_147 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"items": [{"qty": 1}, {"qty": null}]}')
SELECT e.id, (item ->> 'qty')::int AS qty FROM app.events e, jsonb_array_elements(e.payload -> 'items') AS item WHERE item ? 'qty';

-- name: funcs_148 :many
-- expect: ⊤
SELECT x FROM jsonb_array_elements_text('["a", null]'::jsonb) AS x;

-- name: funcs_149 :many
-- expect: ⊤ ⊤
-- witness:
-- witness_params: '[{"a": 1, "b": "x"}, {}]'
SELECT r.a, r.b FROM jsonb_to_recordset(:p1::jsonb) AS r(a int, b text);

-- name: funcs_150 :many
-- expect: NN
SELECT s FROM regexp_split_to_table('a,b,,c', ',') AS s;

-- name: funcs_151 :many
-- expect: NN NN
SELECT u.id, s.part FROM app.users u, regexp_split_to_table(u.email, '@') AS s(part);

-- name: funcs_152 :many
-- expect: NN
-- note: the columns of a built-in set-returning function (pg_get_keywords) are not known to be set
SELECT w.word FROM pg_get_keywords() AS w WHERE w.catcode = 'R';

-- name: funcs_153 :many
-- expect: ⊤
SELECT unnest(u.tags) AS tag FROM app.users u;

-- name: funcs_154 :many
-- expect: NN ⊤
SELECT u.id, unnest(u.tags) AS tag FROM app.users u;

-- name: funcs_155 :many
-- expect: NN ⊤
SELECT u.tags, unnest(u.tags) AS tag FROM app.users u;

-- name: funcs_156 :many
-- expect: NN
SELECT generate_series(1, 3) AS n;

-- name: funcs_157 :many
-- expect: NN NN
SELECT u.id, jsonb_object_keys(u.settings) AS k FROM app.users u;

-- name: funcs_158 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"items": [1]}')
SELECT e.id, jsonb_array_elements(e.payload -> 'items') AS item FROM app.events e;

-- name: funcs_159 :many
-- expect: ⊤ NN
-- note: zipped set-returning calls: the shorter one is padded with NULL, which one is shorter depends on the values
SELECT unnest(ARRAY[1, 2]) AS a, unnest(ARRAY[1, 2, 3]) AS b;

-- name: funcs_160 :many
-- expect: NN NN
SELECT u.id, regexp_split_to_table(u.email, '@') AS part FROM app.users u;

-- name: funcs_161 :many
-- expect: NN NN
-- note: a user function's body is not read (app.display_name is not STRICT)
SELECT u.id, app.display_name(u.name, u.email) AS label FROM app.users u;

-- name: funcs_162 :many
-- expect: NN NN
-- note: a STRICT user function may still return NULL on values: its body is not read
SELECT u.id, app.initials(u.name) AS i FROM app.users u WHERE u.name IS NOT NULL;

-- name: funcs_163 :many
-- expect: NN ⊤
SELECT u.id, app.initials(u.name) AS i FROM app.users u;

-- name: funcs_164 :many
-- expect: NN NN
SELECT u.id, app.initials(u.name) AS i FROM app.users u WHERE app.initials(u.name) IS NOT NULL;

-- name: funcs_165 :many
-- expect: NN ⊤
SELECT o.id, app.vat(o.total) AS vat FROM app.orders o;

-- name: funcs_166 :many
-- expect: NN NN ⊤
-- note: a user set-returning function's rows are values of its row type, no NOT NULL holds on them; its body is not read
SELECT u.id, o.id AS order_id, o.total FROM app.users u CROSS JOIN LATERAL app.user_orders(u.id) AS o;

-- name: funcs_167 :many
-- expect: NN ⊤
-- note: a user set-returning function's rows are values of its row type, no NOT NULL holds on them; its body is not read
SELECT r.id, r.total FROM app.recent_orders(7) AS r;

-- name: funcs_168 :many
-- expect: ⊤
SELECT app.median(o.total) AS m FROM app.orders o;

-- name: funcs_169 :many
-- expect: NN ⊤
SELECT o.user_id, app.median(o.total) AS m FROM app.orders o GROUP BY o.user_id;
