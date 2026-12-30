-- a set-returning call in the select list: the planner runs the list's calls side by side,
-- one that has run out NULL while another has a row, and no row once all have run out
-- (ExecProjectSRF); a strict one gives no row on a NULL argument (ExecMakeFunctionResultSet).
-- But for a GROUP BY or window key's, they run after the Agg and the WindowAgg
-- (grouping_planner). An operator whose function returns a set is such a call too
-- (srf_ops.###)

-- name: one_strict_call :many
-- expect: NN ⊤
-- note: unnest is strict: no row for a post whose tags are NULL; an element may be NULL
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'u'); INSERT INTO public.posts (id, author_id, title, tags) VALUES (1, 1, 't', '{a,NULL}')
SELECT p.tags, unnest(p.tags) AS t FROM public.posts p;

-- name: one_call_null_argument :many
-- expect: ⊥
SELECT unnest(CAST(NULL AS int[])) AS x;

-- name: two_calls_padded :many
-- expect: NN ⊤
-- note: b has run out on the third row
SELECT generate_series(1, 3) AS a, generate_series(1, 2) AS b;

-- name: two_calls_one_null :many
-- expect: NN NUL
-- note: unnest on a NULL gives no row: b is NULL beside a's rows
SELECT generate_series(1, 2) AS a, unnest(CAST(NULL AS int[])) AS b;

-- name: call_in_order_by :many
-- expect: NN
-- note: ORDER BY's call is a select list entry too (resjunk): its rows are the query's
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'u'); INSERT INTO public.posts (id, author_id, title, tags) VALUES (1, 1, 't', '{a}')
SELECT p.tags FROM public.posts p ORDER BY unnest(p.tags);

-- name: call_in_expression :many
-- expect: NN ⊤
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'u'); INSERT INTO public.posts (id, author_id, title, tags) VALUES (1, 1, 't', '{a,NULL}')
SELECT p.tags, upper(unnest(p.tags)) AS t FROM public.posts p;

-- name: call_over_group :many
-- expect: NN NN
-- note: the calls run after the grouping, on each group; title is NOT NULL
SELECT p.author_id, unnest(array_agg(p.title)) AS t FROM public.posts p GROUP BY p.author_id;

-- name: nested_calls :many
-- expect: NN
SELECT generate_series(1, generate_series(1, 2)) AS g;

-- name: call_in_subquery :many
-- expect: ⊤ ⊤
-- note: the subquery's call is its own: a post whose tags are NULL still gives a row
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'u'); INSERT INTO public.posts (id, author_id, title, tags) VALUES (1, 1, 't', NULL), (2, 1, 't', '{a}')
SELECT p.tags, (SELECT unnest(p.tags) LIMIT 1) AS first FROM public.posts p;

-- name: call_beside_window :many
-- expect: ⊤ ⊤
-- note: the planner runs unnest after the WindowAgg: lag reads post 1, whose tags are NULL,
-- though unnest then drops its row
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'u'); INSERT INTO public.posts (id, author_id, title, tags) VALUES (1, 1, 't', NULL), (2, 1, 't', '{a,NULL}')
SELECT unnest(p.tags) AS t, lag(p.tags, 1, '{}') OVER (ORDER BY p.id) AS prev FROM public.posts p;

-- name: calls_on_one_array :many
-- expect: NN ⊤ ⊤
-- note: both calls are strict: no row for a post whose tags are NULL. On a two-dimension
-- array, generate_subscripts(tags, 1) runs out before unnest
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'u'); INSERT INTO public.posts (id, author_id, title, tags) VALUES (1, 1, 't', '{a,NULL}'), (2, 1, 't', '{{a,b},{c,d}}')
SELECT p.tags, unnest(p.tags) AS t, generate_subscripts(p.tags, 1) AS i FROM public.posts p;

-- name: one_strict_operator :many
-- expect: NN NN
-- note: ### is strict: no row for a post whose reviewer is NULL
SELECT p.reviewer_id, p.reviewer_id OPERATOR(srf_ops.###) 2 AS n FROM public.posts p;

-- name: operator_beside_call :many
-- expect: ⊤ ⊤ ⊤
-- note: ### runs beside unnest: a post whose tags are NULL keeps ###'s two rows, and n is
-- NULL once ### has run out
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'u'); INSERT INTO public.posts (id, author_id, title, tags) VALUES (1, 1, 't', NULL), (2, 1, 't', '{a,b,c}')
SELECT p.tags, unnest(p.tags) AS t, 1 OPERATOR(srf_ops.###) 2 AS n FROM public.posts p;

-- name: calls_in_group_by :many
-- expect: ⊤ NN NN
-- note: the GROUP BY keys' calls run side by side before the Agg: the first has run out on
-- the third row
SELECT generate_series(1, 2) AS a, generate_series(1, 3) AS b, count(*) AS c
FROM (VALUES (1)) AS v(x) GROUP BY 1, 2;

-- name: calls_in_two_nodes :many
-- expect: NN NN
-- note: the GROUP BY key's call runs below the Agg, the call over count(*) above it: two
-- ProjectSet nodes, neither pads the other
SELECT generate_series(1, 2) AS k, generate_series(1, CAST(count(*) AS int)) AS s
FROM (VALUES (1), (2)) AS v(x) GROUP BY 1;

-- name: same_call_in_from :many
-- expect: NN NN ⊤
-- note: FROM's generate_series(1, 3) equals a call of the select list but is none of
-- its calls: g never runs out; the select list's b has run out on the third row
SELECT g, generate_series(1, 3) AS a, generate_series(1, 2) AS b FROM generate_series(1, 3) AS g;
