-- aggregates, GROUP BY, HAVING, LIMIT, set-returning functions, unnest, arrays, JSON, windows, FILTER; then the features before them

-- name: fn_000 :many
-- expect: NN
SELECT count(*) FROM orders;

-- name: fn_001 :many
-- expect: NN NN
SELECT count(o.total), count(DISTINCT o.user_id) FROM orders o;

-- name: fn_002 :many
-- expect: ⊤
SELECT max(o.total) FROM orders o;

-- name: fn_003 :many
-- expect: ⊤
SELECT max(o.id) FROM orders o;

-- name: fn_004 :many
-- expect: ⊤
SELECT sum(o.total) FROM orders o WHERE o.total IS NOT NULL;

-- name: fn_005 :many
-- expect: ⊤ ⊤
SELECT min(o.placed), max(o.placed) FROM orders o;

-- name: fn_006 :many
-- expect: ⊤
SELECT avg(o.total) FILTER (WHERE o.total > 0) FROM orders o;

-- name: fn_007 :many
-- expect: ⊤
SELECT string_agg(u.name, ', ') FROM users u;

-- name: fn_008 :many
-- expect: ⊤ ⊤
SELECT bool_and(u.email IS NOT NULL), bool_or(u.manager_id > 0) FROM users u;

-- name: fn_009 :many
-- expect: ⊤ ⊤
SELECT json_agg(u), jsonb_agg(u.email) FROM users u;

-- name: fn_010 :many
-- expect: NN
SELECT COALESCE(sum(o.total), 0) FROM orders o;

-- name: fn_011 :many
-- expect: NN
SELECT COALESCE(json_agg(o ORDER BY o.id), '[]'::json) FROM orders o;

-- name: fn_012 :many
-- expect: NN NUL
SELECT count(*), max(o.total) FROM orders o WHERE false;

-- name: fn_013 :many
-- expect: ⊤
SELECT sum(1) FROM orders o;

-- name: fn_014 :many
-- expect: NUL
SELECT max(u.id) FILTER (WHERE false) FROM users u;

-- name: fn_015 :many
-- expect: NUL
SELECT max(u.manager_id) FROM users u WHERE u.manager_id IS NULL;

-- name: fn_016 :many
-- expect: NN
SELECT count(u.manager_id) FROM users u WHERE u.manager_id IS NULL;

-- name: fn_017 :many
-- expect: ⊤[NUL]
SELECT array_agg(u.manager_id) FROM users u WHERE u.manager_id IS NULL;

-- name: fn_018 :many
-- expect: NN
SELECT count(*) FILTER (WHERE o.total > 10) FROM orders o;

-- name: fn_019 :many
-- expect: ⊤
SELECT sum(o.total) FROM orders o GROUP BY ();

-- name: fn_020 :many
-- expect: NN NN ⊤
SELECT o.user_id, count(*), sum(o.total) FROM orders o GROUP BY o.user_id;

-- name: fn_021 :many
-- expect: NN NN NN
SELECT o.user_id, max(o.id), min(o.placed) FROM orders o GROUP BY o.user_id;

-- name: fn_022 :many
-- expect: NN NN
SELECT o.user_id, sum(o.total) FROM orders o WHERE o.total IS NOT NULL GROUP BY o.user_id;

-- name: fn_023 :many
-- expect: ⊤ NN
SELECT u.manager_id, count(*) FROM users u GROUP BY u.manager_id;

-- name: fn_024 :many
-- expect: ⊤ ⊤
SELECT u.manager_id, max(u.manager_id) FROM users u GROUP BY u.manager_id;

-- name: fn_025 :many
-- expect: NN NN
SELECT u.manager_id, max(u.manager_id) FROM users u WHERE u.manager_id IS NOT NULL GROUP BY u.manager_id;

-- name: fn_026 :many
-- expect: NN
SELECT s.m FROM (SELECT u.manager_id, max(u.manager_id) AS m FROM users u GROUP BY u.manager_id) s WHERE s.manager_id IS NOT NULL;

-- name: fn_027 :many
-- expect: NN NN NN
SELECT u.id, u.name, count(o.id) FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: fn_028 :many
-- expect: NN ⊤ ⊤
SELECT u.id, max(o.total), sum(o.id) FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: fn_029 :many
-- expect: NN NN
SELECT u.id, max(o.id) FROM users u JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: fn_030 :many
-- expect: NN NN
SELECT date_trunc('day', o.placed) AS d, count(*) FROM orders o GROUP BY 1;

-- name: fn_031 :many
-- expect: ⊤ NN
SELECT lower(u.email) AS e, count(*) FROM users u GROUP BY lower(u.email);

-- name: fn_032 :many
-- expect: NN ⊤
SELECT o.user_id, string_agg(o.note, ';' ORDER BY o.id) FROM orders o GROUP BY o.user_id;

-- name: fn_033 :many
-- expect: NN NN
SELECT o.user_id, string_agg(o.note, ';') FROM orders o WHERE o.note IS NOT NULL GROUP BY o.user_id;

-- name: fn_034 :many
-- expect: NN ⊤
SELECT o.user_id, avg(o.total) FILTER (WHERE o.total > 100) FROM orders o GROUP BY o.user_id;

-- name: fn_035 :many
-- expect: NN NN
SELECT o.user_id, count(*) FILTER (WHERE o.total > 100) FROM orders o GROUP BY o.user_id;

-- name: fn_036 :many
-- expect: NN ⊤
SELECT o.user_id, bool_and(o.total > 0) FROM orders o GROUP BY o.user_id;

-- name: fn_037 :many
-- expect: NN NN
SELECT o.user_id, bool_and(o.total > 0) FROM orders o WHERE o.total IS NOT NULL GROUP BY o.user_id;

-- name: fn_038 :many
-- expect: NN NN
SELECT p.id, count(i.order_id) AS n FROM products p LEFT JOIN order_items i ON i.product_id = p.id GROUP BY p.id;

-- name: fn_039 :many
-- expect: ⊤ NN
SELECT u.manager_id, json_agg(u.name) FROM users u GROUP BY u.manager_id;

-- name: fn_040 :many
-- expect: NN ⊤
SELECT o.user_id, jsonb_agg(o.note) FILTER (WHERE o.note IS NOT NULL) FROM orders o GROUP BY o.user_id;

-- name: fn_041 :many
-- expect: NN NN
SELECT o.user_id, COALESCE(jsonb_agg(o.note) FILTER (WHERE o.note IS NOT NULL), '[]') FROM orders o GROUP BY o.user_id;

-- name: fn_042 :many
-- expect: NN
SELECT count(*) FROM orders o GROUP BY o.user_id;

-- name: fn_043 :many
-- expect: NN ⊤
SELECT o.user_id, max(o.total) - min(o.total) FROM orders o GROUP BY o.user_id;

-- name: fn_044 :many
-- expect: NN NN
SELECT o.user_id, sum(i.qty) FROM orders o JOIN order_items i ON i.order_id = o.id GROUP BY o.user_id;

-- name: fn_045 :many
-- expect: NN ⊤
SELECT o.user_id, sum(i.discount) FROM orders o JOIN order_items i ON i.order_id = o.id GROUP BY o.user_id;

-- name: fn_046 :many
-- expect: NN NN ⊤
SELECT o.user_id, o.id, o.total FROM orders o GROUP BY o.user_id, o.id;

-- name: fn_047 :many
-- expect: NN NN
SELECT u.manager_id, count(*) FROM users u GROUP BY u.manager_id HAVING u.manager_id IS NOT NULL;

-- name: fn_048 :many
-- expect: NN NN
SELECT o.user_id, max(o.total) AS m FROM orders o GROUP BY o.user_id HAVING max(o.total) IS NOT NULL;

-- name: fn_049 :many
-- expect: NN ⊤
-- witness: INSERT INTO orders (user_id, total) VALUES (1, NULL), (1, NULL), (1, NULL)
SELECT o.user_id, max(o.total) FROM orders o GROUP BY o.user_id HAVING count(*) > 2;

-- name: fn_050 :many
-- expect: NN
SELECT o.user_id FROM orders o GROUP BY o.user_id HAVING sum(o.total) > 100;

-- name: fn_051 :many
-- expect: NN NN
SELECT o.user_id, sum(o.total) FROM orders o GROUP BY o.user_id HAVING sum(o.total) > 100;

-- name: fn_052 :many
-- expect: ⊤
SELECT s.total FROM order_totals s;

-- name: fn_053 :many
-- expect: NN NN
SELECT s.user_id, s.n FROM order_totals s;

-- name: fn_054 :many
-- expect: NN ⊤
SELECT u.id, t.total FROM users u LEFT JOIN order_totals t ON t.user_id = u.id;

-- name: fn_055 :many
-- expect: NN NN
SELECT u.id, COALESCE(t.n, 0) FROM users u LEFT JOIN order_totals t ON t.user_id = u.id;

-- name: fn_056 :many
-- expect: NN NN
SELECT u.id, (SELECT count(*) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: fn_057 :many
-- expect: NN ⊤
SELECT u.id, (SELECT max(o.total) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: fn_058 :many
-- expect: NN ⊤
SELECT u.id, (SELECT sum(o.total) FROM orders o WHERE o.user_id = u.id AND o.total IS NOT NULL) FROM users u;

-- name: fn_059 :many
-- expect: NN ⊤
SELECT u.id, (SELECT json_agg(o.id) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: fn_060 :many
-- expect: NN NN
SELECT u.id, (SELECT COALESCE(json_agg(o.id), '[]') FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: fn_061 :many
-- expect: NN
SELECT u.id FROM users u WHERE (SELECT count(*) FROM orders o WHERE o.user_id = u.id) > 2;

-- name: fn_062 :many
-- expect: NN NN
SELECT u.id, (SELECT count(*) FROM orders o WHERE o.user_id = u.id HAVING count(*) > 0) IS NULL FROM users u;

-- name: fn_063 :many
-- expect: NN ⊤
SELECT u.id, (SELECT count(*) FROM orders o WHERE o.user_id = u.id HAVING count(*) > 0) FROM users u;

-- name: fn_064 :many
-- expect: ⊤
SELECT u.email FROM users u ORDER BY u.id LIMIT 10;

-- name: fn_065 :many
-- expect: NN
-- witness: INSERT INTO users (id, name, email) VALUES (1, 'a', 'a@x'), (2, 'b', 'b@x'), (3, 'c', 'c@x')
SELECT u.email FROM users u WHERE u.email IS NOT NULL ORDER BY u.id LIMIT 5 OFFSET 2;

-- name: fn_066 :many
-- expect: NN ⊤
SELECT u.id, (SELECT o.total FROM orders o WHERE o.user_id = u.id ORDER BY o.id LIMIT 1) FROM users u;

-- name: fn_067 :many
-- expect: NN ⊤
SELECT u.id, (SELECT o.id FROM orders o WHERE o.user_id = u.id ORDER BY o.placed DESC LIMIT 1) FROM users u;

-- name: fn_068 :many
-- expect: NN
SELECT o.id FROM orders o FETCH FIRST 3 ROWS ONLY;

-- name: fn_069 :many
-- expect: NN
SELECT u.id FROM users u WHERE EXISTS (SELECT 1 FROM orders o WHERE o.user_id = u.id LIMIT 1);

-- name: fn_070 :many
-- expect: NN ⊤
SELECT x.id, x.total FROM (SELECT o.id, o.total FROM orders o ORDER BY o.total DESC NULLS LAST LIMIT 3) x;

-- name: fn_071 :many
-- expect: NN
SELECT u.name FROM users u LIMIT :p1;

-- name: fn_072 :many
-- expect: NN ⊤
SELECT u.id, (SELECT max(o.total) FROM orders o WHERE o.user_id = u.id LIMIT 1) FROM users u;

-- name: fn_073 :many
-- expect: NN
SELECT g.i FROM generate_series(1, 5) AS g(i);

-- name: fn_074 :many
-- expect: NN NN
SELECT u.id, g.d FROM users u, generate_series(1, u.manager_id) AS g(d);

-- name: fn_075 :many
-- expect: NN
SELECT u.manager_id FROM users u, generate_series(1, u.manager_id) AS g(d);

-- name: fn_076 :many
-- expect: NN ⊤
SELECT p.id, t.tag FROM products p, unnest(p.tags) AS t(tag);

-- name: fn_077 :many
-- expect: NN NN
SELECT p.id, t.tag FROM products p, unnest(p.tags) AS t(tag) WHERE t.tag IS NOT NULL;

-- name: fn_078 :many
-- expect: NN ⊤ NN
SELECT p.id, t.tag, t.n FROM products p, unnest(p.tags) WITH ORDINALITY AS t(tag, n);

-- name: fn_079 :many
-- expect: NN ⊤
SELECT p.id, t.tag FROM products p LEFT JOIN LATERAL unnest(p.tags) AS t(tag) ON true;

-- name: fn_080 :many
-- expect: NN ⊤
SELECT po.id, s.v FROM posts po, unnest(po.scores) AS s(v);

-- name: fn_081 :many
-- expect: NN
SELECT po.scores FROM posts po, unnest(po.scores) AS s(v);

-- name: fn_082 :many
-- expect: NN
SELECT s.v FROM unnest(ARRAY[1, 2, 3]) AS s(v);

-- name: fn_083 :many
-- expect: ⊤
SELECT s.v FROM unnest(ARRAY[1, NULL]) AS s(v);

-- name: fn_084 :many
-- expect: NN ⊤
-- note: constants: unnest pads the shorter array with NULL, so a is 1 then 2, b 'x' then NULL (corrected 2026-12-17, was ⊤ ⊤)
SELECT s.a, s.b FROM unnest(ARRAY[1, 2], ARRAY['x']) AS s(a, b);

-- name: fn_085 :many
-- expect: NN NN
SELECT po.id, e.v FROM posts po, jsonb_array_elements(po.links) AS e(v);

-- name: fn_086 :many
-- expect: NN ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO posts (author_id, title, links) VALUES (1, 't', '[null, "a"]')
SELECT po.id, e.v FROM posts po, jsonb_array_elements_text(po.links) AS e(v);

-- name: fn_087 :many
-- expect: NN NN NN
SELECT po.id, k.key, k.value FROM posts po, jsonb_each(po.meta) AS k(key, value);

-- name: fn_088 :many
-- expect: NN NN ⊤
SELECT po.id, k.key, k.value FROM posts po, jsonb_each_text(po.meta) AS k(key, value);

-- name: fn_089 :many
-- expect: NN
SELECT k.k FROM posts po, jsonb_object_keys(po.meta) AS k(k);

-- name: fn_090 :many
-- expect: NN
SELECT w.word FROM posts po, regexp_split_to_table(po.message, ' ') AS w(word);

-- name: fn_091 :many
-- expect: NN NN
SELECT u.id, g.x FROM users u CROSS JOIN LATERAL generate_series(1, 3) AS g(x);

-- name: fn_092 :many
-- expect: NN NN
SELECT g.i, g.n FROM generate_series(1, 3) WITH ORDINALITY AS g(i, n);

-- name: fn_093 :many
-- expect: ⊤
SELECT b.city FROM shops s, unnest(s.branches) AS b(street, city);

-- name: fn_094 :many
-- expect: NN ⊤
SELECT s.id, b.street FROM shops s LEFT JOIN LATERAL unnest(s.branches) AS b(street, city) ON true;

-- name: fn_095 :many
-- expect: NN ⊤
SELECT o.id, x.v FROM orders o, unnest(ARRAY[o.total, o.id]) AS x(v);

-- name: fn_096 :many
-- expect: NN NN
-- note: an element is a witness fixed when unnest reads it, before the WHERE sets o.total (DECISIONS.md, phase 1)
SELECT o.id, x.v FROM orders o, unnest(ARRAY[o.total, o.id]) AS x(v) WHERE o.total IS NOT NULL;

-- name: fn_097 :many
-- expect: NN NN
SELECT u.id, x.v FROM users u, unnest((SELECT array_agg(o.id) FROM orders o WHERE o.user_id = u.id)) AS x(v);

-- name: fn_098 :many
-- expect: NN NN
SELECT po.id, e.value FROM posts po, jsonb_array_elements(po.links) AS e;

-- name: fn_099 :many
-- expect: NN ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO posts (author_id, title, links) VALUES (1, 't', '[null, "a"]')
SELECT po.id, value FROM posts po, jsonb_array_elements_text(po.links) AS e;

-- name: fn_100 :many
-- expect: NN NN
SELECT key, value FROM posts po, jsonb_each(po.meta);

-- name: fn_101 :many
-- expect: NN ⊤
SELECT e.key, e.value FROM posts po, LATERAL jsonb_each_text(po.meta) AS e;

-- name: fn_102 :many
-- expect: ⊤ ⊤
SELECT b.street, b.city FROM shops s, unnest(s.branches) AS b;

-- name: fn_103 :many
-- expect: NN
SELECT p.v FROM posts po, jsonb_path_query(po.meta, '$.lang') AS p(v);

-- name: fn_104 :many
-- expect: ⊤
SELECT b.s FROM shops s, unnest(s.branches) AS b(s);

-- name: fn_105 :many
-- expect: NN
SELECT b.s FROM shops s, unnest(s.branches) AS b(s) WHERE b.s IS NOT NULL;

-- name: fn_106 :many
-- expect: NUL
SELECT b.s FROM unnest(ARRAY[ROW(NULL, 'c')::address]) AS b(s);

-- name: fn_107 :many
-- expect: ⊤ ⊤ ⊤
SELECT z.st, z.ci, z.tag FROM shops s, products p, unnest(s.branches, p.tags) AS z(st, ci, tag);

-- name: fn_108 :many
-- expect: NN ⊤
SELECT z.st, z.ci FROM shops s, products p, unnest(s.branches, p.tags) AS z(st, ci, tag) WHERE z.st IS NOT NULL;

-- name: fn_109 :many
-- expect: ⊤
SELECT z.b FROM posts po, unnest(po.scores, po.scores[2:]) AS z(a, b) WHERE z.a IS NOT NULL;

-- name: fn_110 :many
-- expect: NN ⊤
SELECT x.a, y.b FROM posts po, unnest(po.scores) AS x(a), unnest(po.scores) AS y(b) WHERE x.a IS NOT NULL;

-- name: fn_111 :many
-- expect: ⊤
SELECT v.e FROM (SELECT array_agg(ROW(s.ids)::bag) AS a FROM (SELECT array_agg(o.total ORDER BY o.id) AS ids FROM orders o GROUP BY o.user_id) s) x, unnest(x.a) AS u, unnest(u.ids) AS v(e) WHERE u.ids[1] IS NOT NULL;

-- name: fn_112 :many
-- expect: NN ⊤
SELECT v.e, w.f FROM (SELECT array_agg(ROW(s.ids)::bag) AS a FROM (SELECT array_agg(o.total ORDER BY o.id) AS ids FROM orders o GROUP BY o.user_id) s) x, unnest(x.a) AS u, unnest(u.ids) AS v(e), unnest(u.ids) AS w(f) WHERE v.e IS NOT NULL;

-- name: fn_113 :many
-- expect: NN ⊤
SELECT p.id, unnest(p.tags) AS tag FROM products p;

-- name: fn_114 :many
-- expect: NN
SELECT unnest(ARRAY[1, 2]) AS v;

-- name: fn_115 :many
-- expect: NN ⊤
SELECT po.id, unnest(po.scores) AS s FROM posts po;

-- name: fn_116 :many
-- expect: NN ⊤
SELECT po.scores, unnest(po.scores) FROM posts po;

-- name: fn_117 :many
-- expect: NN NN
SELECT generate_series(1, u.manager_id) AS n, u.manager_id FROM users u;

-- name: fn_118 :many
-- expect: NN
SELECT jsonb_array_elements(po.links) AS e FROM posts po;

-- name: fn_119 :many
-- expect: ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO posts (author_id, title, links) VALUES (1, 't', '[null, "a"]')
SELECT jsonb_array_elements_text(po.links) AS e FROM posts po;

-- name: fn_120 :many
-- expect: ⊤ ⊤
SELECT unnest(p.tags), generate_series(1, 2) FROM products p;

-- name: fn_121 :many
-- expect: NN
SELECT jsonb_object_keys(po.meta) AS k FROM posts po;

-- name: fn_122 :many
-- expect: NN
SELECT unnest((SELECT array_agg(o.id) FROM orders o)) AS v;

-- name: fn_123 :many
-- expect: NN ⊤[NN]
SELECT u.id, (SELECT array_agg(o.id ORDER BY o.id) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: fn_124 :many
-- expect: NN NN[NN@public.orders]
SELECT u.id, COALESCE((SELECT array_agg(o ORDER BY o.id) FROM orders o WHERE o.user_id = u.id), '{}') FROM users u;

-- name: fn_125 :many
-- expect: NN NN[⊤]
SELECT u.id, ARRAY(SELECT o.note FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: fn_126 :many
-- expect: NN ⊤[NN@public.orders]
SELECT u.id, array_agg(o) FILTER (WHERE o.id IS NOT NULL) FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: fn_127 :many
-- expect: NN NN[⊤]
SELECT u.id, array_agg(o.total) FROM users u JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: fn_128 :many
-- expect: ⊤ NN ⊤
SELECT p.tags[1], cardinality(p.tags), array_length(p.tags, 1) FROM products p;

-- name: fn_129 :many
-- expect: NN
SELECT p.tags[1:2] FROM products p;

-- name: fn_130 :many
-- expect: NN ⊤ ⊤
SELECT array_append(p.tags, 'x'), array_remove(po.scores, NULL), array_cat(po.scores, po.scores) FROM products p, posts po;

-- name: fn_131 :many
-- expect: NN NN
SELECT array_to_string(p.tags, ','), string_to_array(p.title, ' ') FROM products p;

-- name: fn_132 :many
-- expect: NN
-- witness: INSERT INTO products (id, sku, name, tags) VALUES (1, 's', 'n', '{sale}')
SELECT p.id FROM products p WHERE 'sale' = ANY(p.tags);

-- name: fn_133 :many
-- expect: NN
SELECT o.id = ANY(ARRAY[1, 2]) FROM orders o;

-- name: fn_134 :many
-- expect: ⊤
SELECT u.id = ANY(s.a) FROM users u, (SELECT array_agg(o.user_id) AS a FROM orders o) s;

-- name: fn_135 :many
-- expect: NN[⊤]
SELECT ARRAY[u.id, u.manager_id] FROM users u;

-- name: fn_136 :many
-- expect: NN[NN]
SELECT ARRAY[u.id, 0] FROM users u;

-- name: fn_137 :many
-- expect: ⊤
SELECT (ARRAY[u.email, 'none'])[1] FROM users u;

-- name: fn_138 :many
-- expect: ⊤
SELECT s.a[1] FROM (SELECT array_agg(o.id) AS a FROM orders o) s;

-- name: fn_139 :many
-- expect: NN
SELECT s.a[1] FROM (SELECT array_agg(o.id) AS a FROM orders o) s WHERE s.a[1] IS NOT NULL;

-- name: fn_140 :many
-- expect: NN[⊤]
SELECT s.a FROM (SELECT array_agg(u.email) AS a FROM users u) s WHERE s.a[1] IS NOT NULL;

-- name: fn_141 :many
-- expect: ⊤[NN]
SELECT array_agg(DISTINCT u.manager_id) FILTER (WHERE u.manager_id IS NOT NULL) FROM users u;

-- name: fn_142 :many
-- expect: NN[⊤]
SELECT array_agg(u.email ORDER BY u.id) FROM users u GROUP BY u.manager_id;

-- name: fn_143 :many
-- expect: NN[NN]
-- note: an element is a witness fixed in the group, before the outer WHERE sets the key (DECISIONS.md, phase 1)
SELECT s.a FROM (SELECT u.manager_id AS k, array_agg(u.manager_id) AS a FROM users u GROUP BY u.manager_id) s WHERE s.k IS NOT NULL;

-- name: fn_144 :many
-- expect: ⊤[NN@public.users]
SELECT array_agg(u) FROM users u;

-- name: fn_145 :many
-- expect: NN[NN@public.users]
SELECT COALESCE(array_agg(u), '{}') FROM users u;

-- name: fn_146 :many
-- expect: ⊤ ⊤ ⊤
SELECT po.meta->'lang', po.meta->>'lang', po.meta#>>'{a,b}' FROM posts po;

-- name: fn_147 :many
-- expect: NN
SELECT po.meta->>'lang' FROM posts po WHERE po.meta->>'lang' IS NOT NULL;

-- name: fn_148 :many
-- expect: NN
SELECT jsonb_build_object('id', u.id, 'email', u.email) FROM users u;

-- name: fn_149 :many
-- expect: ⊤ NN
SELECT to_jsonb(u.email), to_jsonb(u.name) FROM users u;

-- name: fn_150 :many
-- expect: NN
SELECT row_to_json(u) FROM users u;

-- name: fn_151 :many
-- expect: NN ⊤
SELECT jsonb_typeof(po.meta), jsonb_array_length(po.links) FROM posts po;

-- name: fn_152 :many
-- expect: NN NN
SELECT po.meta ? 'lang', po.meta @> '{"draft": true}' FROM posts po;

-- name: fn_153 :many
-- expect: NN
SELECT jsonb_set(po.meta, '{lang}', '"fr"') FROM posts po;

-- name: fn_154 :many
-- expect: NN
SELECT COALESCE(po.links, '[]'::jsonb) FROM posts po;

-- name: fn_155 :many
-- expect: ⊤
SELECT po.links->0 FROM posts po;

-- name: fn_156 :many
-- expect: NN NN
SELECT u.id, jsonb_build_object('orders', COALESCE((SELECT jsonb_agg(o.id) FROM orders o WHERE o.user_id = u.id), '[]')) FROM users u;

-- name: fn_157 :many
-- expect: NN
SELECT json_build_array(u.id, u.email) FROM users u;

-- name: fn_158 :many
-- expect: NN
SELECT jsonb_strip_nulls(po.meta) FROM posts po;

-- name: fn_159 :many
-- expect: ⊤
SELECT (po.meta->>'n')::int FROM posts po;

-- name: fn_160 :many
-- expect: ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO posts (author_id, title, meta) VALUES (1, 't', '{"lang": "en"}'), (1, 't', '["lang"]')
-- note: ? 'lang' is true for a JSON array holding the string "lang" too, where -> 'lang' is NULL (corrected 2026-12-23, was NN)
SELECT po.meta->'lang' FROM posts po WHERE po.meta ? 'lang';

-- name: fn_161 :many
-- expect: NN NN NN
SELECT o.id, row_number() OVER (ORDER BY o.id), rank() OVER (PARTITION BY o.user_id ORDER BY o.total) FROM orders o;

-- name: fn_162 :many
-- expect: NN NN
SELECT o.id, count(*) OVER () FROM orders o;

-- name: fn_163 :many
-- expect: NN ⊤
SELECT o.id, sum(o.total) OVER (PARTITION BY o.user_id) FROM orders o;

-- name: fn_164 :many
-- expect: NN NN
SELECT o.id, sum(o.total) OVER (PARTITION BY o.user_id ORDER BY o.id) FROM orders o WHERE o.total IS NOT NULL;

-- name: fn_165 :many
-- expect: NN NN
SELECT o.id, max(o.id) OVER (ORDER BY o.placed) FROM orders o;

-- name: fn_166 :many
-- expect: NN ⊤ ⊤
SELECT o.id, lag(o.total) OVER (ORDER BY o.id), lead(o.id) OVER (ORDER BY o.id) FROM orders o;

-- name: fn_167 :many
-- expect: NN NN
SELECT o.id, first_value(o.id) OVER (PARTITION BY o.user_id ORDER BY o.id) FROM orders o;

-- name: fn_168 :many
-- expect: NN NN[NN]
SELECT o.id, array_agg(o.id) OVER (PARTITION BY o.user_id) FROM orders o;

-- name: fn_169 :many
-- expect: NN ⊤
SELECT o.id, sum(o.total) OVER (ORDER BY o.id ROWS BETWEEN 1 PRECEDING AND 1 PRECEDING) FROM orders o WHERE o.total IS NOT NULL;

-- name: fn_170 :many
-- expect: NN
SELECT x.n FROM (SELECT o.id, row_number() OVER (PARTITION BY o.user_id ORDER BY o.placed DESC) AS n FROM orders o) x WHERE x.n = 1;

-- name: fn_171 :many
-- expect: NN NN
SELECT o.user_id, sum(count(*)) OVER () FROM orders o GROUP BY o.user_id;

-- name: fn_172 :many
-- expect: NN ⊤
SELECT o.id, last_value(o.note) OVER (ORDER BY o.id) FROM orders o;

-- name: fn_173 :many
-- expect: NN
SELECT last_value(o.note) OVER (ORDER BY o.id) FROM orders o WHERE o.note IS NOT NULL;

-- name: fn_174 :many
-- expect: ⊤ NN ⊤
SELECT lag(o.id) OVER (ORDER BY o.id), lag(o.id, 1, 0) OVER (ORDER BY o.id), lag(o.id, 1, o.total) OVER (ORDER BY o.id) FROM orders o;

-- name: fn_175 :many
-- expect: NUL
SELECT lead(o.id, NULL::int, 0) OVER () FROM orders o;

-- name: fn_176 :many
-- expect: ⊤ ⊤
SELECT nth_value(o.id, 2) OVER (ORDER BY o.id), first_value(o.id) OVER (ORDER BY o.id ROWS BETWEEN 1 PRECEDING AND 1 PRECEDING) FROM orders o;

-- name: fn_177 :many
-- expect: NN ⊤
SELECT o.user_id, first_value(max(o.note)) OVER (ORDER BY o.user_id) FROM orders o GROUP BY o.user_id;

-- name: fn_178 :many
-- expect: NN
SELECT first_value(u.name) OVER w FROM users u WINDOW w AS (ORDER BY u.id);

-- name: fn_179 :many
-- expect: NN ⊤ NN
SELECT lower(u.name), upper(u.email), length(u.name) FROM users u;

-- name: fn_180 :many
-- expect: NN ⊤
SELECT substr(u.name, 1, 2), left(u.email, 3) FROM users u;

-- name: fn_181 :many
-- expect: NN NN
SELECT concat(u.name, u.email), concat_ws(',', u.name, u.email) FROM users u;

-- name: fn_182 :many
-- expect: NN NN ⊤
-- note: expect corrected: to_char of an infinite timestamp is NULL; the original said NN
SELECT date_trunc('month', o.placed), extract(year FROM o.placed), to_char(o.placed, 'YYYY') FROM orders o;

-- name: fn_183 :many
-- expect: ⊤ ⊤
SELECT round(o.total, 2), abs(o.total) FROM orders o;

-- name: fn_184 :many
-- expect: NN
SELECT round(o.total, 2) FROM orders o WHERE o.total IS NOT NULL;

-- name: fn_185 :many
-- expect: NN
SELECT format('%s <%s>', u.name, u.email) FROM users u;

-- name: fn_186 :many
-- expect: NN NN NN
SELECT trim(u.name), replace(u.name, 'a', 'b'), md5(u.name) FROM users u;

-- name: fn_187 :many
-- expect: NN NN NN
SELECT now(), current_date, gen_random_uuid() FROM users u;

-- name: fn_188 :many
-- expect: ⊤ NN
SELECT age(u.born), make_date(2020, 1, 1) FROM users u;

-- name: fn_189 :many
-- expect: NN NN
SELECT regexp_replace(u.name, 'u', 'x'), split_part(u.name, 'u', 2) FROM users u;

-- name: fn_190 :many
-- expect: ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'ux')
SELECT substring(u.name from 'u(.)') FROM users u;

-- name: fn_191 :many
-- expect: NN NN
SELECT strpos(u.name, 'x'), starts_with(u.name, 'u') FROM users u;

-- name: fn_192 :many
-- expect: NN
SELECT coalesce(lower(u.email), 'none') FROM users u;

-- name: fn_193 :many
-- expect: NN
-- witness: INSERT INTO users (id, name, email) VALUES (1, 'a', 'u@x')
SELECT lower(u.email) FROM users u WHERE lower(u.email) LIKE 'u%';

-- name: fn_194 :many
-- expect: NN
SELECT u.email FROM users u WHERE length(u.email) > 2;

-- name: fo_000 :many
-- expect: NN NN ⊤
SELECT u.id, u.name, u.email FROM users u;

-- name: fo_001 :many
-- expect: NN
SELECT u.email FROM users u WHERE u.email IS NOT NULL;

-- name: fo_002 :many
-- expect: NN
SELECT u.email FROM users u WHERE u.email LIKE '%@x';

-- name: fo_003 :many
-- expect: ⊥
-- note: email is the domain email_t, CHECK (VALUE LIKE '%@%'): no stored email is 'a' or 'b', so no row comes (corrected 2026-12-17, was NN)
SELECT u.email FROM users u WHERE u.email = 'a' OR u.email = 'b';

-- name: fo_004 :many
-- expect: NN
SELECT u.email FROM users u WHERE NOT (u.email IS NULL);

-- name: fo_005 :many
-- expect: NUL
SELECT u.email FROM users u WHERE u.email IS NULL;

-- name: fo_006 :many
-- expect: ⊥
-- note: email is the domain email_t, CHECK (VALUE LIKE '%@%'): no stored email is 'a' or 'b', so no row comes (corrected 2026-12-17, was NN)
SELECT u.email FROM users u WHERE u.email IN ('a', 'b');

-- name: fo_007 :many
-- expect: NN
SELECT u.email FROM users u WHERE u.email NOT IN ('a');

-- name: fo_008 :many
-- expect: NN
SELECT u.manager_id FROM users u WHERE u.manager_id BETWEEN 1 AND 3;

-- name: fo_009 :many
-- expect: ⊤
SELECT u.manager_id FROM users u WHERE u.manager_id > 0 IS NOT TRUE;

-- name: fo_010 :many
-- expect: NN
SELECT u.manager_id FROM users u WHERE u.manager_id > 0 IS TRUE;

-- name: fo_011 :many
-- expect: NN
SELECT u.manager_id FROM users u WHERE u.manager_id = u.manager_id;

-- name: fo_012 :many
-- expect: NN
SELECT u.email FROM users u WHERE u.email = :p1::text;

-- name: fo_013 :many
-- expect: ⊤
SELECT u.email FROM users u WHERE u.email IS DISTINCT FROM 'a';

-- name: fo_014 :many
-- expect: ⊥
-- note: email is the domain email_t, CHECK (VALUE LIKE '%@%'): no stored email is 'a', so no row comes (corrected 2026-12-17, was NN)
SELECT u.email FROM users u WHERE u.email IS NOT DISTINCT FROM 'a';

-- name: fo_015 :many
-- expect: ⊤
SELECT u.email FROM users u WHERE u.email = 'a' OR u.id > 2;

-- name: fo_016 :many
-- expect: NN
SELECT u.email FROM users u WHERE (u.email = 'a' OR u.id > 2) AND u.email IS NOT NULL;

-- name: fo_017 :many
-- expect: NN NN
SELECT o.id, u.name FROM orders o JOIN users u ON u.id = o.user_id;

-- name: fo_018 :many
-- expect: NN ⊤
SELECT o.id, u.name FROM orders o LEFT JOIN users u ON u.id = o.user_id;

-- name: fo_019 :many
-- expect: NN NN
SELECT u.id, o.id FROM users u LEFT JOIN orders o ON o.user_id = u.id WHERE o.id IS NOT NULL;

-- name: fo_020 :many
-- expect: NN ⊤
SELECT u.id, o.total FROM users u LEFT JOIN orders o ON o.user_id = u.id AND o.total IS NOT NULL;

-- name: fo_021 :many
-- expect: ⊤ NN
SELECT u.id, o.id FROM users u RIGHT JOIN orders o ON o.user_id = u.id;

-- name: fo_022 :many
-- expect: ⊤ ⊤
SELECT u.id, o.id FROM users u FULL JOIN orders o ON o.user_id = u.id;

-- name: fo_023 :many
-- expect: NN NN
SELECT u.id, o.id FROM users u FULL JOIN orders o ON o.user_id = u.id WHERE u.id IS NOT NULL AND o.id IS NOT NULL;

-- name: fo_024 :many
-- expect: NN NN
SELECT a.id, b.id FROM users a CROSS JOIN users b;

-- name: fo_025 :many
-- expect: NN ⊤
SELECT a.name, m.name FROM users a LEFT JOIN users m ON m.id = a.manager_id;

-- name: fo_026 :many
-- expect: NN NN
SELECT a.name, m.name FROM users a JOIN users m ON m.id = a.manager_id;

-- name: fo_027 :many
-- expect: NN ⊤ ⊤
SELECT o.id, i.qty, p.title FROM orders o LEFT JOIN order_items i ON i.order_id = o.id LEFT JOIN products p ON p.id = i.product_id;

-- name: fo_028 :many
-- expect: NN NN NN
-- note: order_items.product_id is NOT NULL and references products: the LEFT JOIN always finds the product, whose title is NOT NULL
SELECT o.id, i.qty, p.title FROM orders o JOIN order_items i ON i.order_id = o.id LEFT JOIN products p ON p.id = i.product_id;

-- name: fo_029 :many
-- expect: NN ⊤
SELECT u.id, o.total FROM users u LEFT JOIN orders o ON o.user_id = u.id WHERE o.note IS NOT NULL OR u.id > 0;

-- name: fo_030 :many
-- expect: NN NN
SELECT u.name, o.note FROM users u JOIN orders o ON o.user_id = u.id AND o.note IS NOT NULL;

-- name: fo_031 :many
-- expect: NN ⊤
SELECT u.name, m.email FROM users u LEFT JOIN users m ON m.id = u.manager_id AND m.email IS NOT NULL;

-- name: fo_032 :many
-- expect: NN
SELECT CASE WHEN u.email IS NULL THEN 'none' ELSE u.email END FROM users u;

-- name: fo_033 :many
-- expect: ⊤
SELECT CASE WHEN u.manager_id > 0 THEN u.email END FROM users u;

-- name: fo_034 :many
-- expect: NN
SELECT CASE u.manager_id WHEN 1 THEN 'one' WHEN 2 THEN 'two' ELSE 'other' END FROM users u;

-- name: fo_035 :many
-- expect: NN
SELECT CASE WHEN u.email IS NOT NULL THEN u.email ELSE u.name END FROM users u;

-- name: fo_036 :many
-- expect: NN
SELECT COALESCE(u.email, u.name) FROM users u;

-- name: fo_037 :many
-- expect: ⊤
SELECT COALESCE(u.email, NULL) FROM users u;

-- name: fo_038 :many
-- expect: NN
SELECT COALESCE(u.manager_id, u.id, 0) FROM users u;

-- name: fo_039 :many
-- expect: ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'u1')
SELECT NULLIF(u.name, 'u1') FROM users u;

-- name: fo_040 :many
-- expect: NUL
SELECT NULLIF(u.email, 'x') FROM users u WHERE u.email IS NULL;

-- name: fo_041 :many
-- expect: NN
SELECT GREATEST(u.id, u.manager_id) FROM users u;

-- name: fo_042 :many
-- expect: ⊤
SELECT LEAST(u.manager_id, NULL) FROM users u;

-- name: fo_043 :many
-- expect: ⊤
SELECT u.id + u.manager_id FROM users u;

-- name: fo_044 :many
-- expect: NN NN
SELECT u.id * 2, -u.id FROM users u;

-- name: fo_045 :many
-- expect: ⊤
SELECT u.name || u.email FROM users u;

-- name: fo_046 :many
-- expect: NN
SELECT u.name || '!' FROM users u;

-- name: fo_047 :many
-- expect: ⊤
SELECT u.manager_id::text FROM users u;

-- name: fo_048 :many
-- expect: NN
SELECT u.id::text FROM users u;

-- name: fo_049 :many
-- expect: NN
SELECT CAST(u.email AS varchar(5)) FROM users u WHERE u.email IS NOT NULL;

-- name: fo_050 :many
-- expect: NN NUL NN
SELECT 1, NULL::int, 'a';

-- name: fo_051 :many
-- expect: ⊤
SELECT :p1::int;

-- name: fo_052 :many
-- expect: NN NN
SELECT u.email IS NULL, u.email IS DISTINCT FROM 'a' FROM users u;

-- name: fo_053 :many
-- expect: ⊤
SELECT u.email = 'a' FROM users u;

-- name: fo_054 :many
-- expect: NN
SELECT u.email = 'a' FROM users u WHERE u.email IS NOT NULL;

-- name: fo_055 :many
-- expect: NN NN
SELECT u.manager_id > 1 AND false, u.manager_id > 1 OR true FROM users u;

-- name: fo_056 :many
-- expect: ⊤
SELECT NOT (u.manager_id > 1) FROM users u;

-- name: fo_057 :many
-- expect: NN
SELECT u.email LIKE 'a%' FROM users u WHERE u.email IS NOT NULL;

-- name: fo_058 :many
-- expect: ⊤
SELECT (SELECT m.name FROM users m WHERE m.id = u.manager_id) FROM users u;

-- name: fo_059 :many
-- expect: NN
SELECT u.id FROM users u WHERE EXISTS (SELECT 1 FROM orders o WHERE o.user_id = u.id);

-- name: fo_060 :many
-- expect: NN
SELECT u.email FROM users u WHERE EXISTS (SELECT 1 FROM orders o WHERE o.user_id = u.id AND u.email IS NOT NULL);

-- name: fo_061 :many
-- expect: NN
SELECT u.id FROM users u WHERE u.id IN (SELECT o.user_id FROM orders o);

-- name: fo_062 :many
-- expect: NN
SELECT u.id IN (SELECT o.user_id FROM orders o) FROM users u;

-- name: fo_063 :many
-- expect: ⊤
SELECT u.manager_id IN (SELECT o.user_id FROM orders o) FROM users u;

-- name: fo_064 :many
-- expect: ⊤
SELECT u.id NOT IN (SELECT m.manager_id FROM users m) FROM users u;

-- name: fo_065 :many
-- expect: NN
SELECT u.id = ANY(SELECT o.user_id FROM orders o) FROM users u;

-- name: fo_066 :many
-- expect: NN
SELECT u.id > ALL(SELECT o.user_id FROM orders o) FROM users u;

-- name: fo_067 :many
-- expect: NN
SELECT x.e FROM (SELECT u.email AS e FROM users u WHERE u.email IS NOT NULL) x;

-- name: fo_068 :many
-- expect: NN ⊤
SELECT u.id, l.total FROM users u CROSS JOIN LATERAL (SELECT o.total FROM orders o WHERE o.user_id = u.id ORDER BY o.id LIMIT 1) l;

-- name: fo_069 :many
-- expect: NN ⊤
SELECT u.id, l.total FROM users u LEFT JOIN LATERAL (SELECT o.total FROM orders o WHERE o.user_id = u.id) l ON true;

-- name: fo_070 :many
-- expect: NN
SELECT u.id FROM users u WHERE NOT EXISTS (SELECT 1 FROM orders o WHERE o.user_id = u.id);

-- name: fo_071 :many
-- expect: ⊤
SELECT (SELECT o.note FROM orders o WHERE o.id = u.id) FROM users u;

-- name: fo_072 :many
-- expect: ⊤
SELECT u.email FROM users u UNION SELECT o.note FROM orders o;

-- name: fo_073 :many
-- expect: NN
SELECT u.name FROM users u UNION ALL SELECT o.note FROM orders o WHERE o.note IS NOT NULL;

-- name: fo_074 :many
-- expect: NN
SELECT u.email FROM users u INTERSECT SELECT o.note FROM orders o WHERE o.note IS NOT NULL;

-- name: fo_075 :many
-- expect: ⊤
SELECT u.email FROM users u EXCEPT SELECT o.note FROM orders o;

-- name: fo_076 :many
-- expect: NN ⊤
SELECT u.id, u.email FROM users u UNION ALL SELECT o.id, NULL FROM orders o;

-- name: fo_077 :many
-- expect: NN
WITH m AS (SELECT u.id, u.email FROM users u WHERE u.email IS NOT NULL) SELECT m.email FROM m;

-- name: fo_078 :many
-- expect: NN NN
-- note: a.id = b.id on a key makes b the same row as a: the engine reads no keys
WITH m AS (SELECT u.id, u.email FROM users u) SELECT a.email, b.email FROM m a JOIN m b ON a.id = b.id WHERE a.email IS NOT NULL;

-- name: fo_079 :many
-- expect: NN NN
SELECT a.id, a.email FROM active a;

-- name: fo_080 :many
-- expect: NN ⊤
SELECT u.id, a.email FROM users u LEFT JOIN active a ON a.id = u.id;

-- name: fo_081 :many
-- expect: NN
WITH t AS (SELECT o.user_id, o.total FROM orders o) SELECT t.user_id FROM t;

-- name: fo_082 :many
-- expect: ⊤
SELECT s.addr FROM shops s;

-- name: fo_083 :many
-- expect: ⊤
SELECT (s.addr).city FROM shops s;

-- name: fo_084 :many
-- expect: NN
SELECT (s.addr).city FROM shops s WHERE (s.addr).city IS NOT NULL;

-- name: fo_085 :many
-- expect: NN
SELECT s.addr FROM shops s WHERE s.addr IS NOT NULL;

-- name: fo_086 :many
-- expect: NN
SELECT (s.addr).street FROM shops s WHERE s.addr IS NOT NULL;

-- name: fo_087 :many
-- expect: NN@public.users
SELECT u FROM users u;

-- name: fo_088 :many
-- expect: NN
SELECT ROW(u.id, u.email) FROM users u;

-- name: fo_089 :many
-- expect: ⊤
SELECT (u).email FROM users u;

-- name: fo_090 :many
-- expect: NN@public.orders
SELECT o FROM orders o JOIN users u ON u.id = o.user_id;

-- name: fo_091 :many
-- expect: ⊤@public.users
SELECT m FROM users u LEFT JOIN users m ON m.id = u.manager_id;

-- name: fo_092 :many
-- expect: NN
SELECT ROW(u.id, u.name)::text FROM users u;

-- name: fo_093 :many
-- expect: ⊤
SELECT DISTINCT u.email FROM users u;

-- name: fo_094 :many
-- expect: ⊤ NN
SELECT DISTINCT ON (u.manager_id) u.manager_id, u.name FROM users u ORDER BY u.manager_id, u.id;

-- name: fo_095 :many
-- expect: NN
SELECT u.name FROM users u ORDER BY u.email NULLS FIRST;
