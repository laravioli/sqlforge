-- what the engine doesn't read yet (DML, grouping sets, WITH RECURSIVE's self-reference) is
-- answered by the query around it: any row, its columns each maybe NULL; the rest of the
-- statement is read

-- name: dml_with_read_by_select :many
-- expect: NN ⊤
-- note: x.note is a counter's note, untouched by the UPDATE: maybe NULL
WITH x AS (UPDATE public.counters SET value = value + 1 RETURNING key, note)
SELECT u.id, x.note FROM public.users u, x;

-- name: dml_with_beside_select :many
-- expect: NN NN
WITH x AS (DELETE FROM public.sessions WHERE expires_at < now() RETURNING user_id)
SELECT p.id, p.title FROM public.posts p;

-- name: dml_with_joined :many
-- expect: NN NN
-- note: the join's = is strict: a matched row has x.value and p.views both non-NULL
WITH x AS (UPDATE public.counters SET value = value + 1 RETURNING value)
SELECT p.id, x.value FROM public.posts p JOIN x ON x.value = p.views;

-- name: grouping_sets_subquery :many
-- expect: NN ⊤
-- note: ROLLUP's last group, every row together, has its product_id NULL
SELECT o.id, s.p
FROM public.orders o,
     LATERAL (SELECT i.product_id AS p FROM public.order_items i WHERE i.order_id = o.id
              GROUP BY ROLLUP (i.product_id)) s;

-- name: grouping_sets_count :many
-- expect: NN NN
-- note: count(*) is never NULL, in every grouping set
SELECT o.id, s.n
FROM public.orders o,
     LATERAL (SELECT count(*) AS n FROM public.order_items i WHERE i.order_id = o.id
              GROUP BY ROLLUP (i.product_id)) s;

-- name: grouping_sets_arm :many
-- expect: ⊤ NN
-- note: the second arm's ROLLUP gives a row whose order_id is NULL
SELECT u.id AS k, 1 AS one FROM public.users u
UNION ALL
SELECT i.order_id, 1 FROM public.order_items i GROUP BY ROLLUP (i.order_id);

-- name: grouping_sets_view :many
-- expect: ⊤ NN
-- note: the view's ROLLUP gives a last row whose k is NULL; count(*) is never NULL
SELECT r.k, r.n FROM unread.rollup r;

-- name: recursive_joined :many
-- expect: NN NN
-- note: r.n = p.views is strict: a matched row has r.n non-NULL
WITH RECURSIVE r(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM r WHERE n < 3)
SELECT p.id, r.n FROM public.posts p JOIN r ON r.n = p.views;

-- name: recursive_terms :many
-- expect: NN ⊤
-- note: n counts from 1; note is a user's bio, carried through the recursion
WITH RECURSIVE r(n, note) AS (
    SELECT 1, u.bio FROM public.users u
    UNION ALL
    SELECT n + 1, note FROM r WHERE n < 3
)
SELECT r.n, r.note FROM r;
