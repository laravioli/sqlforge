-- application queries with casts (formatting, parameters, typed NULLs, text holding numbers, enums, domains, composites)

-- name: cast_000 :many
-- expect: NN NN
SELECT u.id::text AS id, u.email::varchar(200) AS email FROM app.users u;

-- name: cast_001 :many
-- expect: NN NN
SELECT o.id, o.created_at::date AS day FROM app.orders o;

-- name: cast_002 :many
-- expect: NN ⊤
SELECT o.id, o.shipped_at::date AS shipped_day FROM app.orders o;

-- name: cast_003 :many
-- expect: NN ⊤
SELECT o.id, o.total::float8 AS total FROM app.orders o;

-- name: cast_004 :many
-- expect: NN NN
SELECT o.id, o.total::float8 AS total FROM app.orders o WHERE o.total IS NOT NULL;

-- name: cast_005 :many
-- expect: NN
SELECT count(*)::int AS n FROM app.orders o WHERE o.status = 'paid';

-- name: cast_006 :many
-- expect: NN NN ⊤
SELECT o.user_id, count(*)::int AS n, sum(o.total)::numeric(14,2) AS spent FROM app.orders o GROUP BY o.user_id;

-- name: cast_007 :many
-- expect: NN NN
SELECT p.id, CAST(p.price AS numeric(12,2)) AS price FROM app.products p WHERE p.price > 0;

-- name: cast_008 :many
-- expect: NN ⊤
SELECT p.id, p.stock::bigint AS stock FROM app.products p;

-- name: cast_009 :many
-- expect: NN NN
SELECT p.id, COALESCE(p.stock, 0)::bigint AS stock FROM app.products p;

-- name: cast_010 :many
-- expect: NN NN
SELECT p.id, COALESCE(p.price::text, 'n/a') AS price_label FROM app.products p;

-- name: cast_011 :many
-- expect: NN NN
SELECT r.id, r.rating::numeric / 5 AS score FROM app.reviews r WHERE r.rating IS NOT NULL;

-- name: cast_012 :many
-- expect: NN ⊤
SELECT r.id, r.rating::float8 / NULLIF(r.rating, 0) AS ratio FROM app.reviews r;

-- name: cast_013 :many
-- expect: NN NN
SELECT u.id, u.is_admin::int AS admin_flag FROM app.users u;

-- name: cast_014 :many
-- expect: NN NUL
SELECT u.id, u.deleted_at::text AS deleted FROM app.users u WHERE u.deleted_at IS NULL;

-- name: cast_015 :many
-- expect: NN ⊤
SELECT u.id, u.tags::text AS tags_txt FROM app.users u;

-- name: cast_016 :many
-- expect: NN ⊤
SELECT e.id, e.state::text AS state FROM app.events e;

-- name: cast_017 :many
-- expect: NN NN
SELECT e.id, e.state::text AS state FROM app.events e WHERE e.state = 'paid'::app.order_state;

-- name: cast_018 :many
-- expect: NN NN
SELECT e.id, e.ref::text AS ref FROM app.events e WHERE e.ref = :p1::uuid;

-- name: cast_019 :many
-- expect: NN NN ⊤
-- note: expect corrected: ::time of an infinite timestamp is NULL (timestamp_time); the original said NN
SELECT e.id, e.happened_at::date AS day, e.happened_at::time AS t FROM app.events e;

-- name: cast_020 :many
-- expect: NN NUL
SELECT u.id, NULL::text AS note FROM app.users u;

-- name: cast_021 :many
-- expect: NN ⊤
SELECT u.id, u.name FROM app.users u UNION ALL SELECT o.user_id, NULL::text FROM app.orders o;

-- name: cast_022 :many
-- expect: NN NN ⊤
SELECT o.id, 'order'::text AS kind, o.total FROM app.orders o UNION ALL SELECT r.id, 'review'::text, NULL::numeric FROM app.reviews r;

-- name: cast_023 :many
-- expect: NN NN NN
SELECT u.id, '{}'::jsonb AS meta, '[]'::json AS items FROM app.users u;

-- name: cast_024 :many
-- expect: NN NN
SELECT u.id, COALESCE(u.settings, '{}'::jsonb) AS settings FROM app.users u;

-- name: cast_025 :many
-- expect: NN NN
SELECT u.id, COALESCE(u.tags, '{}'::text[]) AS tags FROM app.users u;

-- name: cast_026 :many
-- expect: NN NN
SELECT u.id, COALESCE(u.tags, ARRAY[]::text[]) AS tags FROM app.users u;

-- name: cast_027 :many
-- expect: NN NN NN
SELECT '1 day'::interval AS one_day, 42::bigint AS answer, 'x'::char(1) AS c;

-- name: cast_028 :many
-- expect: NUL
SELECT CAST(NULL AS int) AS nothing;

-- name: cast_029 :many
-- expect: NN ⊤
SELECT o.id, CASE WHEN o.coupon IS NULL THEN NULL::numeric ELSE o.total END AS discounted FROM app.orders o;

-- name: cast_030 :many
-- expect: NN ⊤
SELECT u.id, CASE WHEN u.is_admin THEN 'admin'::text ELSE NULL END AS role FROM app.users u;

-- name: cast_031 :many
-- expect: NN NN
SELECT now()::date AS today, CURRENT_DATE::text AS today_txt;

-- name: cast_032 :many
-- expect: NN NN
SELECT u.id, (now() - u.created_at)::interval AS age FROM app.users u;

-- name: cast_033 :many
-- expect: NN NN
SELECT u.id, CURRENT_DATE - u.created_at::date AS days FROM app.users u;

-- name: cast_034 :many
-- expect: NN NN
SELECT u.id, ARRAY[u.id]::bigint[] AS ids FROM app.users u;

-- name: cast_035 :many
-- expect: ⊤ ⊤
SELECT :p1::int AS page, :p2::text AS q;

-- name: cast_036 :many
-- expect: NN
SELECT COALESCE(:p1::int, 20) AS page_size;

-- name: cast_037 :many
-- expect: NN ⊤
SELECT u.id, u.name FROM app.users u WHERE u.id = :p1::bigint;

-- name: cast_038 :many
-- expect: NN NN
SELECT u.id, u.name FROM app.users u WHERE u.name = :p1::text;

-- name: cast_039 :many
-- expect: NN ⊤
SELECT u.id, u.name FROM app.users u WHERE (:p1::text IS NULL OR u.name = :p1::text);

-- name: cast_040 :many
-- expect: NN ⊤ NN
SELECT p.id, p.category, p.price FROM app.products p WHERE (:p1::text IS NULL OR p.category = :p1::text) AND p.price IS NOT NULL;

-- name: cast_041 :many
-- expect: NN NN
SELECT o.id, o.coupon FROM app.orders o WHERE o.coupon = ANY(:p1::text[]);

-- name: cast_042 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (id, user_id, status, total, created_at) VALUES (1, 1, 'new', 10, now())
-- witness_params: '{1}', 5
SELECT o.id, o.total FROM app.orders o WHERE o.id = ANY(:p1::bigint[]) AND o.total >= :p2::numeric;

-- name: cast_043 :many
-- expect: NN NN
SELECT o.id, o.shipped_at FROM app.orders o WHERE o.shipped_at >= :p1::timestamptz AND o.shipped_at < :p2::timestamptz;

-- name: cast_044 :many
-- expect: NN NN
SELECT o.id, o.shipped_at FROM app.orders o WHERE o.shipped_at::date = :p1::date;

-- name: cast_045 :many
-- expect: NN NN
SELECT o.id, o.created_at FROM app.orders o WHERE o.created_at > now() - :p1::interval;

-- name: cast_046 :many
-- expect: NN NN
SELECT u.id, u.deleted_at FROM app.users u WHERE u.deleted_at > now() - (:p1::int * interval '1 day');

-- name: cast_047 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, state) VALUES ('k', now(), 'new')
-- witness_params: 'new'
SELECT e.id, e.state FROM app.events e WHERE e.state = :p1::app.order_state;

-- name: cast_048 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, state) VALUES ('k', now(), 'new')
-- witness_params: '{new}'
SELECT e.id, e.state FROM app.events e WHERE e.state::text = ANY(:p1::text[]);

-- name: cast_049 :many
-- expect: NN NN
SELECT e.id, e.user_id FROM app.events e WHERE e.user_id = COALESCE(:p1::bigint, e.user_id);

-- name: cast_050 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, amount_txt) VALUES ('k', now(), '150')
SELECT e.id, e.amount_txt FROM app.events e WHERE e.amount_txt::numeric > 100;

-- name: cast_051 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, amount_txt) VALUES ('k', now(), '5')
-- witness_params: 1, 10
SELECT e.id, e.amount_txt::numeric AS amount FROM app.events e WHERE e.amount_txt::numeric BETWEEN :p1 AND :p2;

-- name: cast_052 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, day_txt) VALUES ('k', now(), CURRENT_DATE::text)
SELECT e.id, e.day_txt::date AS day FROM app.events e WHERE e.day_txt::date >= CURRENT_DATE - 30;

-- name: cast_053 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, day_txt) VALUES ('k', now(), '2026-01-01')
SELECT e.id, e.day_txt FROM app.events e WHERE e.day_txt::date IN ('2026-01-01', '2026-06-01');

-- name: cast_054 :many
-- expect: NN NN
SELECT e.id, e.score::int AS score FROM app.events e WHERE e.score::int <> 0;

-- name: cast_055 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.addresses (user_id, zip, country) VALUES (1, '75001', 'fr')
SELECT u.id, a.zip::int AS zip FROM app.users u JOIN app.addresses a ON a.user_id = u.id WHERE a.zip ~ '^[0-9]{5}$';

-- name: cast_056 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.addresses (user_id, city, zip, country) VALUES (1, 'Paris', '75001', 'fr')
SELECT u.id, a.city FROM app.users u LEFT JOIN app.addresses a ON a.user_id = u.id AND a.zip::text LIKE '75%';

-- name: cast_057 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.addresses (user_id, zip, country) VALUES (1, '75001', 'fr')
SELECT u.id, a.zip FROM app.users u JOIN app.addresses a ON a.user_id::text = u.id::text WHERE a.zip::text LIKE '75%';

-- name: cast_058 :many
-- expect: NN NN
SELECT e.id, e.kind FROM app.events e JOIN app.users u ON u.id = e.user_id::bigint;

-- name: cast_059 :many
-- expect: NN ⊤
SELECT e.id, u.email FROM app.events e LEFT JOIN app.users u ON u.id = e.user_id::bigint;

-- name: cast_060 :many
-- expect: NN NN
SELECT e.id, e.user_id FROM app.events e JOIN app.users u ON u.id::text = e.user_id::text;

-- name: cast_061 :many
-- expect: NN NN
SELECT e.id, e.payload FROM app.events e WHERE e.payload::text <> '{}';

-- name: cast_062 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"age": 20}')
SELECT e.id, e.payload FROM app.events e WHERE e.payload::jsonb ? 'age';

-- name: cast_063 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"active": true}')
SELECT e.id, e.payload FROM app.events e WHERE e.payload @> '{"active": true}'::jsonb;

-- name: cast_064 :many
-- expect: NN NN
SELECT e.id, e.flags FROM app.events e WHERE e.flags && ARRAY[1, 2]::int[];

-- name: cast_065 :many
-- expect: NN NN
SELECT e.id, e.flags FROM app.events e WHERE 3 = ANY(e.flags::int[]);

-- name: cast_066 :many
-- expect: NN NN
SELECT u.id, u.tags FROM app.users u WHERE u.tags::text[] @> ARRAY[:p1]::text[];

-- name: cast_067 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x')
SELECT u.id, u.created_at FROM app.users u WHERE u.created_at::date = CURRENT_DATE;

-- name: cast_068 :many
-- expect: NN NN
SELECT o.id, o.total FROM app.orders o WHERE o.total::int % 2 = 0;

-- name: cast_069 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.orders (user_id, status, created_at, coupon) VALUES (1, 'new', now(), 'welcome')
SELECT o.id, o.coupon FROM app.orders o WHERE upper(o.coupon::text) = 'WELCOME';

-- name: cast_070 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, amount_txt) VALUES ('k', now(), '150')
SELECT e.id, CASE WHEN e.amount_txt::numeric >= 100 THEN 'big' WHEN e.amount_txt::numeric < 100 THEN 'small' END AS size FROM app.events e WHERE e.amount_txt IS NOT NULL;

-- name: cast_071 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.events (kind, happened_at, amount_txt) VALUES ('k', now(), '150')
SELECT e.id, CASE WHEN e.amount_txt::numeric >= 100 THEN 'big' WHEN e.amount_txt::numeric < 100 THEN 'small' END AS size FROM app.events e;

-- name: cast_072 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.events (kind, happened_at, amount_txt) VALUES ('k', now(), '5')
SELECT e.id, NULLIF(e.amount_txt, '')::numeric AS amount FROM app.events e;

-- name: cast_073 :many
-- expect: NN NN
SELECT e.id, COALESCE(e.amount_txt::numeric, 0) AS amount FROM app.events e;

-- name: cast_074 :many
-- expect: NN NN
SELECT e.id, COALESCE(e.day_txt::date, e.happened_at::date) AS day FROM app.events e;

-- name: cast_075 :many
-- expect: NN ⊤
SELECT e.id, CASE e.state WHEN 'paid'::app.order_state THEN e.score::text ELSE 'unpaid' END AS label FROM app.events e;

-- name: cast_076 :many
-- expect: NN ⊤
SELECT o.id, CASE WHEN o.total::numeric > 0 THEN o.total::text END AS t FROM app.orders o;

-- name: cast_077 :many
-- expect: NN NN
SELECT o.id, CASE WHEN o.shipped_at IS NOT NULL THEN o.shipped_at::date ELSE o.created_at::date END AS d FROM app.orders o;

-- name: cast_078 :many
-- expect: NN NN
SELECT u.id, CASE WHEN u.settings IS NULL THEN 'none' ELSE u.settings::text END AS s FROM app.users u;

-- name: cast_079 :many
-- expect: NN NN
SELECT u.id, GREATEST(u.created_at::date, COALESCE(u.deleted_at::date, '1970-01-01'::date)) AS d FROM app.users u;

-- name: cast_080 :many
-- expect: NN NN
SELECT e.id, e.day_txt::date IS NULL AS no_day FROM app.events e;

-- name: cast_081 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, day_txt) VALUES ('k', now(), '2026-01-01')
SELECT e.id, e.day_txt FROM app.events e WHERE e.day_txt::date IS NOT NULL;

-- name: cast_082 :many
-- expect: NN NUL
SELECT e.id, e.day_txt FROM app.events e WHERE e.day_txt::date IS NULL;

-- name: cast_083 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, day_txt) VALUES ('k', now(), '2026-01-01')
SELECT d.id, d.day FROM (SELECT e.id, e.day_txt::date AS day FROM app.events e) d WHERE d.day IS NOT NULL;

-- name: cast_084 :many
-- expect: NN NUL
SELECT d.id, d.day FROM (SELECT e.id, e.day_txt::date AS day FROM app.events e) d WHERE d.day IS NULL;

-- name: cast_085 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, amount_txt) VALUES ('k', now(), '5')
WITH amounts AS (SELECT e.id, e.amount_txt::numeric AS amount FROM app.events e) SELECT a.id, a.amount FROM amounts a WHERE a.amount > 0;

-- name: cast_086 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x'); INSERT INTO app.events (kind, happened_at, user_id, amount_txt) VALUES ('k', now(), 1, '5')
WITH amounts AS (SELECT e.user_id, sum(e.amount_txt::numeric) AS total FROM app.events e GROUP BY e.user_id) SELECT u.id, a.total FROM app.users u LEFT JOIN amounts a ON a.user_id = u.id;

-- name: cast_087 :many
-- expect: NN NUL
SELECT u.id, x.uid FROM app.users u LEFT JOIN (SELECT e.user_id::bigint AS uid FROM app.events e WHERE e.user_id IS NOT NULL) x ON x.uid = u.id WHERE x.uid IS NULL;

-- name: cast_088 :many
-- expect: NN NUL
SELECT u.id, x.kind FROM app.users u LEFT JOIN (SELECT e.user_id::bigint AS uid, e.kind FROM app.events e WHERE e.user_id IS NOT NULL) x ON x.uid = u.id WHERE x.uid IS NULL;

-- name: cast_089 :many
-- expect: NN NN
SELECT u.id, x.kind FROM app.users u LEFT JOIN (SELECT e.user_id::bigint AS uid, e.kind FROM app.events e) x ON x.uid = u.id WHERE x.uid IS NOT NULL;

-- name: cast_090 :many
-- expect: NN NN
SELECT e.id, e.price FROM app.events e WHERE e.price IS NOT NULL;

-- name: cast_091 :many
-- expect: NN NN
SELECT e.id, (e.price).amount AS amount FROM app.events e WHERE (e.price).amount IS NOT NULL;

-- name: cast_092 :many
-- expect: NN NN
SELECT e.id, (e.price).currency AS cur FROM app.events e WHERE e.price IS NOT NULL;

-- name: cast_093 :many
-- expect: NN NN
SELECT e.id, ROW(e.score, 'EUR')::app.money_amount AS price FROM app.events e;

-- name: cast_094 :many
-- expect: NN NN
SELECT e.id, (ROW(e.score, 'EUR')::app.money_amount).currency AS cur FROM app.events e;

-- name: cast_095 :many
-- expect: NN NN
SELECT e.id, COALESCE(e.price, ROW(0, 'EUR')::app.money_amount) AS price FROM app.events e;

-- name: cast_096 :many
-- expect: NN NN
SELECT e.id, e.price = ROW(10, 'USD')::app.money_amount AS is_ten FROM app.events e WHERE e.price IS NOT NULL;

-- name: cast_097 :many
-- expect: NN
-- witness: INSERT INTO app.events (kind, happened_at, price) VALUES ('k', now(), ROW(10, 'USD'))
SELECT e.id FROM app.events e WHERE e.price IN (ROW(10, 'USD')::app.money_amount, ROW(5, 'EUR')::app.money_amount);

-- name: cast_098 :many
-- expect: NN NN
SELECT e.id, e.place FROM app.events e WHERE (e.place).lat::int BETWEEN -90 AND 90;

-- name: cast_099 :many
-- expect: NN ⊤
SELECT e.id, e.place::text AS place FROM app.events e;

-- name: cast_100 :many
-- expect: NN NN
SELECT e.id, e.payload::text AS raw FROM app.events e WHERE e.payload IS NOT NULL;

-- name: cast_101 :many
-- expect: NN NN
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"age": 20}')
SELECT e.id, (e.payload->>'age')::int AS age FROM app.events e WHERE (e.payload->>'age')::int >= 18;

-- name: cast_102 :many
-- expect: NN ⊤
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"active": true}')
SELECT e.id, (e.payload->>'active')::boolean AS active FROM app.events e;

-- name: cast_103 :many
-- expect: NN
-- witness: INSERT INTO app.events (kind, happened_at, payload) VALUES ('k', now(), '{"active": true}')
SELECT e.id FROM app.events e WHERE (e.payload->>'active')::boolean;

-- name: cast_104 :many
-- expect: NN NN NN
SELECT e.kind, e.happened_at::date AS day, count(*) AS n FROM app.events e GROUP BY e.kind, e.happened_at::date;

-- name: cast_105 :many
-- expect: NN ⊤
SELECT e.happened_at::date AS day, sum(e.score)::float8 AS total FROM app.events e GROUP BY 1 ORDER BY 1;

-- name: cast_106 :many
-- expect: NN
SELECT DISTINCT e.state::text AS state FROM app.events e WHERE e.state IS NOT NULL;

-- name: cast_107 :many
-- expect: NN ⊤
SELECT e.id, e.score::text || ' pts' AS label FROM app.events e;

-- name: cast_108 :many
-- expect: NN NN
SELECT e.id, e.kind || ':' || e.id::text AS tag FROM app.events e;

-- name: cast_109 :many
-- expect: NN NN
SELECT e.id, e.flags::text[] AS flags_txt FROM app.events e WHERE cardinality(e.flags) > 0;

-- name: cast_110 :many
-- expect: NN NN
SELECT e.id, e.kind::app.req_text AS kind FROM app.events e;

-- name: cast_111 :many
-- expect: NN NN
-- note: a cast to a NOT NULL domain fails on NULL; the engine reads a domain as its base type
SELECT u.id, u.name::app.req_text AS name FROM app.users u;

-- name: cast_112 :many
-- expect: NN
SELECT 'app.users'::regclass::oid AS oid;

-- name: cast_113 :many
-- expect: NN NN
-- witness: INSERT INTO app.users (id, email) VALUES (1, 'a@x')
SELECT u.id, u.email::app.email_addr AS email FROM app.users u;

-- name: cast_114 :many
-- expect: NN NN
SELECT i.order_id, i.qty::app.qty AS qty FROM app.order_items i;

-- name: cast_115 :many
-- expect: NN
SELECT u.id FROM app.users u WHERE u.id::text IN (SELECT e.user_id::text FROM app.events e);

-- name: cast_116 :many
-- expect: NN ⊤
SELECT u.id, u.id::text IN (SELECT e.user_id::text FROM app.events e) AS has_events FROM app.users u;

-- name: cast_117 :many
-- expect: NN NN
SELECT u.id, u.id::text IN (SELECT e.user_id::text FROM app.events e WHERE e.user_id IS NOT NULL) AS has_events FROM app.users u;

-- name: cast_118 :many
-- expect: NN NN
SELECT u.id, EXISTS (SELECT 1 FROM app.events e WHERE e.user_id::bigint = u.id) AS has FROM app.users u;

-- name: cast_119 :many
-- expect: NN ⊤
SELECT u.id, u.id = ANY(:p1::bigint[]) AS selected FROM app.users u;

-- name: cast_120 :many
-- expect: NN ⊤
SELECT e.id, 1 = ANY(e.flags) AS has_one FROM app.events e WHERE e.flags IS NOT NULL;

-- name: cast_121 :many
-- expect: NN NN
SELECT e.id, e.score::int = ANY(ARRAY[1, 2, 3]) AS low FROM app.events e WHERE e.score IS NOT NULL;
