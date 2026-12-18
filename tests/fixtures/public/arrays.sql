-- arrays: values, elements and the rows they hold

-- name: arr_000 :many
-- expect: NN ⊤[NN@public.orders]
SELECT u.id, (SELECT array_agg(o ORDER BY o.id) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: arr_001 :many
-- expect: NN NN[NN@public.orders]
SELECT u.id, COALESCE((SELECT array_agg(o ORDER BY o.id) FROM orders o WHERE o.user_id = u.id), '{}') FROM users u;

-- name: arr_002 :many
-- expect: NN NN[NN@public.orders]
SELECT u.id, ARRAY(SELECT o FROM orders o WHERE o.user_id = u.id ORDER BY o.id) FROM users u;

-- name: arr_003 :many
-- expect: NN NN[NN@public.orders]
SELECT u.id, array_agg(o) FROM users u JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: arr_004 :many
-- expect: NN NN[⊤@public.orders]
SELECT u.id, array_agg(o) FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: arr_005 :many
-- expect: NN ⊤[NN@public.orders]
SELECT u.id, array_agg(o) FILTER (WHERE o.id IS NOT NULL) FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: arr_006 :many
-- expect: NN NN[NN@public.orders]
SELECT u.id, COALESCE(array_agg(o) FILTER (WHERE o.id IS NOT NULL), '{}') FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: arr_007 :many
-- expect: NN NN[⊤] NN[⊤] ⊤[NN]
SELECT u.id, array_agg(o.total), array_agg(o.id), array_agg(o.id ORDER BY o.id DESC) FILTER (WHERE o.id > 0) FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: arr_008 :many
-- expect: NN NN[⊤] NN[NN]
SELECT u.id, array_agg(o.total), array_agg(DISTINCT o.user_id) FROM users u JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: arr_009 :many
-- expect: NN ⊤[NN@public.orders]
SELECT u.id, x.orders FROM users u CROSS JOIN LATERAL (SELECT array_agg(o) AS orders FROM orders o WHERE o.user_id = u.id) x;

-- name: arr_010 :many
-- expect: NN ⊤[NN@public.orders]
SELECT u.id, x.orders FROM users u LEFT JOIN LATERAL (SELECT array_agg(o) AS orders FROM orders o WHERE o.user_id = u.id) x ON true;

-- name: arr_011 :many
-- expect: NN ⊤[NN]
SELECT u.id, (SELECT array_agg(ROW(o.id, o.total)) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: arr_012 :many
-- expect: NN ⊤[NN]
SELECT u.id, (SELECT array_agg(ROW(o.id, o.total, ARRAY[o.note])::order_line) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: arr_013 :many
-- expect: NN ⊤[⊤]
SELECT u.id, (SELECT array_agg(CASE WHEN o.total > 10 THEN o.id END) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: arr_014 :many
-- expect: NN NN[NN@public.orders] ⊤[⊤]
SELECT v.id, v.orders, (SELECT array_agg(o.note) FROM orders o WHERE o.user_id = v.id) FROM order_lists v;

-- name: arr_015 :many
-- expect: NN ⊤[NN]
-- note: array_agg of arrays is a two-dimensional array of their elements, o.id and o.user_id, both NOT NULL
SELECT u.id, (SELECT array_agg(ARRAY[o.id, o.user_id]) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: arr_016 :many
-- expect: ⊤[NN@public.users]
SELECT array_agg(u) FROM users u;

-- name: arr_017 :many
-- expect: ⊤[NN@public.users]
SELECT array_agg(u.*) FROM users u;

-- name: arr_018 :many
-- expect: NN[NN@public.users]
SELECT array_agg(u) FROM users u GROUP BY u.manager_id;

-- name: arr_019 :many
-- expect: NN[NN]
SELECT array_agg(u.id) FROM users u GROUP BY u.manager_id HAVING count(*) > 1;

-- name: arr_020 :many
-- expect: ⊤[NN]
SELECT array_agg(u.email) FROM users u WHERE u.email IS NOT NULL;

-- name: arr_021 :many
-- expect: NUL[⊥@public.users]
SELECT array_agg(u) FROM users u WHERE false;

-- name: arr_022 :many
-- expect: NUL[⊥@public.users]
SELECT array_agg(u) FILTER (WHERE false) FROM users u;

-- name: arr_023 :many
-- expect: NN[NN@public.users]
-- note: expect corrected: the default frame ends at the current row, which the array holds; the original said ⊤
SELECT array_agg(u) OVER (ORDER BY u.id) FROM users u;

-- name: arr_024 :many
-- expect: ⊤[⊤]
SELECT array_agg(s.e) FROM (SELECT u.email AS e FROM users u) s;

-- name: arr_025 :many
-- expect: ⊤[NN@public.users]
SELECT array_agg(u) FROM users u UNION ALL SELECT ARRAY(SELECT m FROM users m);

-- name: arr_026 :many
-- expect: ⊤[NN@public.users]
SELECT NULLIF(array_agg(u), '{}') FROM users u;

-- name: arr_027 :many
-- expect: ⊤[NN@public.users]
SELECT l.everyone FROM user_lists l;

-- name: arr_028 :many
-- expect: ⊤@public.orders
SELECT (array_agg(o ORDER BY o.id))[1] FROM orders o;

-- name: arr_029 :many
-- expect: NN ⊤@public.orders ⊤
SELECT u.id, ((SELECT array_agg(o ORDER BY o.id) FROM orders o WHERE o.user_id = u.id))[1], (((SELECT array_agg(o ORDER BY o.id) FROM orders o WHERE o.user_id = u.id))[1]).total FROM users u;

-- name: arr_030 :many
-- expect: ⊤@public.users ⊤ ⊤[NN@public.users] ⊤[NN@public.users] ⊤[NN@public.users]
SELECT s.a[1], (s.a[1]).name, s.a[1:2], s.a[:1], s.a[2:] FROM (SELECT array_agg(u ORDER BY u.id) AS a FROM users u) s;

-- name: arr_031 :many
-- expect: NN
SELECT (s.a[1]).name FROM (SELECT array_agg(u) AS a FROM users u) s WHERE NOT (s.a[1] IS NULL);

-- name: arr_032 :many
-- expect: NN[⊤]
SELECT s.a FROM (SELECT array_agg(u.email) AS a FROM users u) s WHERE s.a[1] IS NOT NULL;

-- name: arr_033 :many
-- expect: NN[⊤] NN
SELECT s.a, s.a[1] FROM (SELECT array_agg(u.email ORDER BY u.id) AS a FROM users u) s WHERE s.a[1] IS NOT NULL;

-- name: arr_034 :many
-- expect: NN NN
SELECT t.members[1] IS NULL, (t.members[1]).id FROM teams t WHERE t.members[1] IS NOT NULL;

-- name: arr_035 :many
-- expect: ⊤[⊤] NN[⊤] ⊤[⊤] ⊤ ⊤ ⊤
SELECT t.members, t.tags, t.ids, t.members[1], t.tags[1], t.ids[2] FROM teams t;

-- name: arr_036 :many
-- expect: NN[⊤] NN[⊤] NN[⊤] NN[⊤] ⊤
SELECT t.tags[1:2], t.tags[:1], t.tags[2:], t.tags[t.id:], (t.tags[1:2])[1] FROM teams t;

-- name: arr_037 :many
-- expect: NN NUL NUL
-- note: constants: PostgreSQL's array_get_element gives NULL when the subscripts are not as many as the dimensions (ndim != nSubscripts), so [1] of a 2-D array and [1][1] of a 1-D one are NULL, [2][1] of the 2x2 one is 3; PostgreSQL 18 returns (3, NULL, NULL) (corrected 2026-12-17, was ⊤ ⊤ ⊤)
SELECT (ARRAY[ARRAY[1, 2], ARRAY[3, 4]])[2][1], (ARRAY[ARRAY[1, 2]])[1], (ARRAY[1, 2])[1][1];

-- name: arr_038 :many
-- expect: ⊤@public.users
SELECT l.everyone[1] FROM user_lists l;

-- name: arr_039 :many
-- expect: NN NN
-- note: (ARRAY[email, name])[2] is name, NOT NULL (corrected 2026-12-17, was NN ⊤)
SELECT u.id, (ARRAY[u.email, u.name])[2] FROM users u;

-- name: arr_040 :many
-- expect: NN[⊤@public.users] NN[NN] NN[NN@public.users] NN[⊤]
-- note: ARRAY[ARRAY[u]] is a two-dimensional array whose one element is u (arrp_001)
SELECT ARRAY[u, NULL], ARRAY[u.id, 1], ARRAY[ARRAY[u]], ARRAY[u.email] FROM users u;

-- name: arr_041 :many
-- expect: NN[⊥] NN[⊥] NUL[⊥] NN[⊥]
-- note: constants: the arrays are empty or NULL, so no element ever comes (corrected 2026-12-17, was NN[NN@public.users] NN[NN] NUL[⊥] NN[NN])
SELECT '{}'::users[], ARRAY[]::int[], NULL::int[], '{}'::int[][];

-- name: arr_042 :many
-- expect: NN[⊤]
SELECT '{1,NULL}'::int[];

-- name: arr_043 :many
-- expect: NN[NN@public.users]
SELECT CASE WHEN u.id > 1 THEN ARRAY[u] ELSE '{}' END FROM users u;

-- name: arr_044 :many
-- expect: ⊤[⊤]
SELECT CASE WHEN u.id > 1 THEN t.members END FROM users u, teams t;

-- name: arr_045 :many
-- expect: NN[⊤]
SELECT ARRAY[t.tags, t.tags] FROM teams t;

-- name: arr_046 :many
-- expect: ⊤[NN@public.users]
SELECT array_agg(u)::users[] FROM users u;

-- name: arr_047 :many
-- expect: ⊤[NN@public.users]
-- note: the text round trip keeps each element: a row of users, never NULL
SELECT array_agg(u)::text::users[] FROM users u;

-- name: arr_048 :many
-- expect: NN[NN]
SELECT ARRAY(SELECT o.user_id FROM orders o);

-- name: arr_049 :many
-- expect: NN
SELECT u.id FROM users u WHERE u.id = ANY(ARRAY(SELECT o.user_id FROM orders o));

-- name: arr_050 :many
-- expect: NN NN[NN@public.orders] ⊤@public.orders
WITH c AS (SELECT u.id, COALESCE((SELECT array_agg(o ORDER BY o.id) FROM orders o WHERE o.user_id = u.id), '{}') AS os FROM users u) SELECT c.id, c.os, c.os[1] FROM c;

-- name: arr_051 :many
-- expect: ⊤[NN@public.orders] ⊤[NN@public.orders]
WITH c AS (SELECT (SELECT array_agg(o ORDER BY o.id) FROM orders o WHERE o.user_id = u.id) AS os FROM users u) SELECT a.os, b.os FROM c a, c b;

-- name: arr_052 :many
-- expect: NN[⊤@public.orders]
SELECT ARRAY(SELECT o FROM orders o) UNION ALL SELECT ARRAY[NULL::orders];

-- name: arr_053 :many
-- expect: NN[NN]
SELECT ARRAY(SELECT o FROM orders o) UNION ALL SELECT ARRAY['(1,1,,,2026-01-01 00:00:00+00,,pending,)'::orders];

-- name: arr_054 :many
-- expect: NN[NN]
SELECT ARRAY(SELECT o.id FROM orders o) INTERSECT SELECT ARRAY(SELECT o.user_id FROM orders o);

-- name: arr_055 :many
-- expect: NN[NN@public.orders]
SELECT ARRAY(SELECT o FROM orders o) EXCEPT SELECT ARRAY(SELECT o FROM orders o WHERE o.id > 2);

-- name: arr_056 :many
-- expect: NN[⊤@public.users]
SELECT CASE WHEN u.id > 1 THEN ARRAY[u] ELSE ARRAY[NULL::users] END FROM users u;

-- name: arr_057 :many
-- expect: NN[⊤]
SELECT CASE WHEN u.id > 1 THEN ARRAY[u] ELSE ARRAY[t.lead] END FROM users u, teams t;

-- name: arr_058 :many
-- expect: NN[⊤] ⊤
SELECT COALESCE(t.members, ARRAY[t.lead]), (COALESCE(t.members, ARRAY[t.lead]))[1] FROM teams t;

-- name: arr_059 :many
-- expect: NN ⊤[NN@public.orders] ⊤[NN]
SELECT u.id, s.os, s.ids FROM users u, LATERAL (SELECT array_agg(o) AS os, array_agg(o.id) AS ids FROM orders o WHERE o.user_id = u.id) s;

-- name: arr_060 :many
-- expect: ⊤[NN@public.orders]
-- note: array_agg of arrays is a two-dimensional array of their elements: the view's orders rows, never NULL
SELECT array_agg(v.orders) FROM order_lists v WHERE cardinality(v.orders) = 1;

-- name: arr_061 :many
-- expect: NN ⊤@public.orders ⊤
SELECT u.id, (ARRAY(SELECT o FROM orders o WHERE o.user_id = u.id))[1], ((ARRAY(SELECT o FROM orders o WHERE o.user_id = u.id))[1]).total FROM users u;

-- name: arr_062 :many
-- expect: NN ⊤[⊤]
SELECT o.id, (SELECT array_agg(t.members[1]) FROM teams t) FROM orders o;

-- name: arr_063 :many
-- expect: NN[NN@public.users]
SELECT x.a FROM (SELECT array_agg(u) AS a FROM users u) x WHERE (x.a[1]).email IS NOT NULL;

-- name: arr_064 :many
-- expect: NN[⊤]
SELECT x.e FROM (SELECT array_agg(u.email) AS e FROM users u GROUP BY u.manager_id) x WHERE x.e[1] IS NULL;

-- name: arr_065 :many
-- expect: NN NN
SELECT u.id, u.id = ANY(ARRAY(SELECT o.user_id FROM orders o)) FROM users u;

-- name: arr_066 :many
-- expect: NN[NN]
SELECT (s.c).codes FROM (SELECT ROW('n', ARRAY[1, 2])::badge AS c) s;

-- name: arr_067 :many
-- expect: NN[⊤]
SELECT (s.c).codes FROM (SELECT ROW('n', ARRAY[1, NULL])::badge AS c) s;

-- name: arr_068 :many
-- expect: NUL[⊥]
SELECT (s.c).codes FROM (SELECT ROW('n', NULL)::badge AS c) s;

-- name: arr_069 :many
-- expect: NN
-- note: constants: codes[1] of ROW('n', ARRAY[1, 2]) is 1 (corrected 2026-12-17, was ⊤)
SELECT (s.c).codes[1] FROM (SELECT ROW('n', ARRAY[1, 2])::badge AS c) s;

-- name: arr_070 :many
-- expect: ⊤[⊤] ⊤[⊤]
SELECT (c.badge).codes, ((s.r).badge).codes FROM crews c, (SELECT c2 AS r FROM crews c2) s;

-- name: arr_071 :many
-- expect: NN[NN]
SELECT (s.c).codes FROM (SELECT ROW('n', ARRAY(SELECT o.id FROM orders o))::badge AS c) s;

-- name: arr_072 :many
-- expect: ⊤[NN]
SELECT (s.c).codes FROM (SELECT ROW(u.name, (SELECT array_agg(o.id) FROM orders o WHERE o.user_id = u.id))::badge AS c FROM users u) s;

-- name: arr_073 :many
-- expect: NN[NN]
SELECT (s.c).codes FROM (SELECT ROW(u.name, COALESCE((SELECT array_agg(o.id) FROM orders o WHERE o.user_id = u.id), '{}'))::badge AS c FROM users u) s;

-- name: arr_074 :many
-- expect: NN[NN]
SELECT (x.c).codes FROM (SELECT ROW('a', ARRAY[1])::badge AS c UNION ALL SELECT ROW('b', ARRAY[2, 3])::badge) x;

-- name: arr_075 :many
-- expect: ⊤[⊤]
SELECT (x.c).codes FROM (SELECT ROW('a', ARRAY[1])::badge AS c UNION ALL SELECT c.badge FROM crews c) x;

-- name: arr_076 :many
-- expect: ⊤[⊤] ⊤
-- note: an element of an array whose elements are unknown stays unknown (its facts keyed by the subscript), so its type is not kept
SELECT (c.badges[1]).codes, ((c.badges[1]).codes)[1] FROM crews c;

-- name: arr_077 :many
-- expect: NN[NN]
SELECT s.b FROM (SELECT ARRAY[ROW('x', ARRAY[1])::badge] AS b) s;

-- name: arr_078 :many
-- expect: NN[NN]
-- note: constants: the field codes of the one element is ARRAY[1] (corrected 2026-12-17, was ⊤[NN])
SELECT (s.b[1]).codes FROM (SELECT ARRAY[ROW('x', ARRAY[1])::badge] AS b) s;

-- name: arr_079 :many
-- expect: NN[NN]
SELECT (s.b[1]).codes FROM (SELECT ARRAY[ROW('x', ARRAY[1])::badge] AS b) s WHERE (s.b[1]).codes IS NOT NULL;

-- name: arr_080 :many
-- expect: ⊤[NN]
SELECT array_agg(c.badge) FROM crews c WHERE (c.badge).codes IS NOT NULL;

-- name: arr_081 :many
-- expect: NN[⊤]
SELECT (s.a[1]).codes FROM (SELECT array_agg(c.badge) AS a FROM crews c WHERE (c.badge).codes IS NOT NULL) s WHERE NOT (s.a[1] IS NULL);

-- name: arr_082 :many
-- expect: NN ⊤[⊤]
SELECT u.id, ((SELECT array_agg(ROW(o.id, o.total, ARRAY[o.note])::order_line) FROM orders o WHERE o.user_id = u.id)[1]).notes FROM users u;

-- name: arr_083 :many
-- expect: NN
SELECT (x.a[1]).name FROM (SELECT CASE WHEN u.id > 1 THEN ARRAY[u] ELSE ARRAY[m] END AS a FROM users u, users m) x WHERE NOT (x.a[1] IS NULL);

-- name: arr_084 :many
-- expect: ⊤
SELECT (x.a[1]).name FROM (SELECT CASE WHEN u.id > 1 THEN ARRAY[u] ELSE ARRAY[t.lead] END AS a FROM users u, teams t) x WHERE NOT (x.a[1] IS NULL);

-- name: arr_085 :many
-- expect: NN
SELECT (x.a[1]).email FROM (SELECT CASE WHEN u.email IS NOT NULL THEN ARRAY[u] ELSE ARRAY[m] END AS a FROM users u, users m WHERE m.email IS NOT NULL) x WHERE NOT (x.a[1] IS NULL);

-- name: arr_086 :many
-- expect: NN
SELECT (x.a[1]).email FROM (SELECT array_agg(u) AS a FROM users u WHERE u.email IS NOT NULL UNION ALL SELECT ARRAY(SELECT m FROM users m WHERE m.email IS NOT NULL)) x WHERE NOT (x.a[1] IS NULL);

-- name: arr_087 :many
-- expect: ⊤
SELECT (x.a[1]).email FROM (SELECT array_agg(u) AS a FROM users u WHERE u.email IS NOT NULL UNION ALL SELECT ARRAY(SELECT m FROM users m)) x WHERE NOT (x.a[1] IS NULL);

-- name: arr_088 :many
-- expect: NN
SELECT (x.a[1]).email FROM (SELECT COALESCE((SELECT array_agg(u) FROM users u WHERE u.email IS NOT NULL), '{}') AS a) x WHERE NOT (x.a[1] IS NULL);

-- name: arr_089 :many
-- expect: ⊤[NN@public.users]
SELECT x.a FROM (SELECT array_agg(u) AS a FROM users u WHERE u.email IS NOT NULL UNION ALL SELECT ARRAY(SELECT m FROM users m)) x;

-- name: arr_090 :many
-- expect: NN
WITH c AS (SELECT array_agg(u) AS a FROM users u WHERE u.email IS NOT NULL) SELECT (c.a[1]).email FROM c WHERE NOT (c.a[1] IS NULL);

-- name: arr_091 :many
-- expect: NN NN
-- note: x and y read the one row of c: the WHERE keeps it when a[1] is a row, and every element has an email (WHERE u.email IS NOT NULL) (corrected 2026-12-17, was NN ⊤)
WITH c AS (SELECT array_agg(u) AS a FROM users u WHERE u.email IS NOT NULL) SELECT (x.a[1]).email, (y.a[1]).email FROM c x, c y WHERE NOT (x.a[1] IS NULL);

-- name: arr_092 :many
-- expect: NN
SELECT (l.everyone[1]).email FROM mailed_lists l WHERE NOT (l.everyone[1] IS NULL);

-- name: arr_093 :many
-- expect: ⊤[NN@public.users]
SELECT l.everyone FROM mailed_lists l;

-- name: arr_094 :many
-- expect: ⊤[NN@public.teams]
SELECT array_agg(t) FROM teams t;

-- name: arr_095 :many
-- expect: ⊤[⊤]
SELECT (s.a[1]).members FROM (SELECT array_agg(t) AS a FROM teams t) s;

-- name: arr_096 :many
-- expect: NN[⊤]
SELECT (s.a[1]).tags FROM (SELECT array_agg(t) AS a FROM teams t) s WHERE NOT (s.a[1] IS NULL);

-- name: arr_097 :many
-- expect: ⊤
SELECT (s.a[1]).lead FROM (SELECT array_agg(t) AS a FROM teams t) s;

-- name: arr_098 :many
-- expect: ⊤
SELECT ((s.a[1]).members)[1] FROM (SELECT array_agg(t) AS a FROM teams t) s;

-- name: arr_099 :many
-- expect: NN
SELECT ((s.a[1:2])[1]).name FROM (SELECT array_agg(u) AS a FROM users u) s WHERE NOT ((s.a[1:2])[1] IS NULL);

-- name: arr_100 :many
-- expect: ⊤
-- witness: INSERT INTO users (id, name, email) VALUES (1, 'a', 'a@x'), (2, 'b', 'b@x')
SELECT (s.a[2]).email FROM (SELECT array_agg(u ORDER BY u.id) AS a FROM users u) s WHERE (s.a[1]).email IS NOT NULL;

-- name: arr_101 :many
-- expect: NN
SELECT (s.a[1]).email FROM (SELECT array_agg(u ORDER BY u.id) AS a FROM users u) s WHERE (s.a[1]).email IS NOT NULL;

-- name: arr_102 :many
-- expect: ⊤
-- witness: INSERT INTO users (id, name, email) VALUES (1, 'a', 'a@x'), (2, 'b', 'b@x')
SELECT s.a[2] FROM (SELECT array_agg(u.email ORDER BY u.id) AS a FROM users u) s WHERE s.a[1] IS NOT NULL;

-- name: arr_103 :many
-- expect: NN[⊤]
SELECT t.ids FROM teams t WHERE t.ids[1] IS NOT NULL;

-- name: arr_104 :many
-- expect: ⊤
-- witness: INSERT INTO users (id, name, email) VALUES (1, 'a', 'a@x'), (2, 'b', 'b@x'), (3, 'c', NULL); INSERT INTO teams (id, members, tags) SELECT k.id, ARRAY[u1, u2], '{}' FROM (VALUES (1, 1), (2, 3)) AS k(id, first), users u1, users u2 WHERE u1.id = k.first AND u2.id = 2
SELECT (t.members[1]).email FROM teams t WHERE (t.members[1]).id IS NOT NULL AND (t.members[2]).email IS NOT NULL;

-- name: arrp_000 :many
-- expect: NN[⊥] NN[⊥] NUL[⊥]
SELECT '{}'::users[], ARRAY[]::int[], NULL::int[];

-- name: arrp_001 :many
-- expect: NN[⊤@public.users] NN[NN] NN[NN@public.users]
-- note: unnest reads a two-dimensional array element by element
SELECT ARRAY[u, NULL], ARRAY[u.id, 1], ARRAY[ARRAY[u]] FROM users u;

-- name: arrp_002 :many
-- expect: ⊤@public.users ⊤ ⊤[NN@public.users]
-- note: array_agg is NULL on no user
SELECT s.a[1], (s.a[1]).name, s.a[1:2] FROM (SELECT array_agg(u) AS a FROM users u) s;

-- name: arrp_003 :many
-- expect: ⊤[⊤] NN[⊤] ⊤[⊤] ⊤ ⊤ NN[⊤]
-- note: members holds users values, not rows (PostgreSQL accepts '(1,,,)'); a slice of a non-NULL array is never NULL
SELECT t.members, t.tags, t.ids, t.members[1], t.tags[1], t.tags[1:2] FROM teams t;

-- name: arrp_004 :many
-- expect: NN NN[⊤] NN[NN]
SELECT u.id, array_agg(o.total), array_agg(o.id) FROM users u JOIN orders o ON o.user_id = u.id GROUP BY u.id;
