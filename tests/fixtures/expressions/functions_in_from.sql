-- a function in FROM: its rows, as the executor makes them (ExecMakeTableFunctionResult,
-- FunctionNext). A set-returning call gives its rows, none on a NULL argument when it is
-- strict; any other expression one row, its value; several functions side by side, the
-- shorter padded with NULLs

-- name: srf_strict_arguments :many
-- expect: NN ⊤
-- note: unnest is strict: no row for a post whose tags are NULL; an element may be NULL
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'u'); INSERT INTO public.posts (id, author_id, title, tags) VALUES (1, 1, 't', '{a,NULL}')
SELECT p.tags, t FROM public.posts p, unnest(p.tags) AS t;

-- name: srf_null_argument :many
-- expect: ⊥
SELECT x FROM unnest(CAST(NULL AS int[])) AS x;

-- name: no_set_null :many
-- expect: NUL
-- note: a call that returns no set gives one row, its NULL too
SELECT l FROM lower(NULL) AS l;

-- name: no_set_value :many
-- expect: NN NN
SELECT p.id, l FROM public.posts p, lower(p.title) AS l;

-- name: expression_in_from :many
-- expect: NN
SELECT c FROM COALESCE(CAST(NULL AS int), 2) AS c;

-- name: constant_in_from :many
-- expect: NN
SELECT x FROM CAST('1' AS integer) AS x;

-- name: null_row :many
-- expect: NUL NUL
-- note: one_pair is strict: not called on NULL, its row a row of NULLs
SELECT p.a, p.b FROM fn_from.one_pair(NULL) AS p;

-- name: row_after_a_hole :many
-- expect: NN NN
-- note: one_pair(1) is ROW(1, 'x'); b sits after the dropped attribute
SELECT p.a, p.b FROM fn_from.one_pair(1) AS p;

-- name: out_parameters :many
-- expect: NN NN
-- note: jsonb_each gives each key and its value as jsonb, a JSON null too: neither is NULL
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'u'); INSERT INTO public.posts (id, author_id, title, meta) VALUES (1, 1, 't', '{"k": null}')
SELECT e.key, e.value FROM public.posts p, jsonb_each(p.meta) AS e;

-- name: boolean_column :many
-- expect: NN
-- note: WHERE f keeps the rows where f is true
SELECT f FROM fn_from.flags() AS f WHERE f;

-- name: boolean_column_value :many
-- expect: ⊤
SELECT f FROM fn_from.flags() AS f;

-- name: ordinality :many
-- expect: NN
SELECT g.n FROM generate_series(1, 3) WITH ORDINALITY AS g (v, n);

-- name: rows_from_padded :many
-- expect: NN ⊤
-- note: the second function has run out on the third row
SELECT r.a, r.b FROM ROWS FROM (generate_series(1, 3), generate_series(1, 2)) AS r (a, b);

-- name: rows_from_strict_one :many
-- expect: ⊤ ⊤
-- note: generate_series gives rows for a post whose tags are NULL; n is NULL past its second row
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'u'); INSERT INTO public.posts (id, author_id, title, tags) VALUES (1, 1, 't', NULL), (2, 1, 't', '{a,b,c}')
SELECT p.tags, r.n FROM public.posts p, ROWS FROM (unnest(p.tags), generate_series(1, 2)) AS r (t, n);

-- name: several_unnest :many
-- expect: NN ⊤
-- note: unnest(a, b) is ROWS FROM (unnest(a), unnest(b)): b has run out on the second row
SELECT u.a, u.b FROM unnest(ARRAY[1, 2], ARRAY['x']) AS u (a, b);

-- name: lateral_left_join :many
-- expect: NN ⊤
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'u'); INSERT INTO public.posts (id, author_id, title, tags) VALUES (1, 1, 't', NULL), (2, 1, 't', '{a}')
SELECT p.id, t FROM public.posts p LEFT JOIN LATERAL unnest(p.tags) AS t ON true;

-- name: in_view :many
-- expect: NN
SELECT v.g FROM fn_from.v v;

-- name: empty_in_exists :many
-- expect: ⊥
SELECT 1 AS one WHERE EXISTS (SELECT FROM unnest(CAST(NULL AS int[])) AS x);

-- name: strict_lateral_text :many
-- expect: NN NN
-- note: regexp_split_to_table is strict, and never gives a NULL piece
-- witness: INSERT INTO public.users (id, name, bio) VALUES (1, 'u', 'a b')
SELECT u.bio, w FROM public.users u, regexp_split_to_table(u.bio, ' ') AS w;

-- name: variadic_null_in_from :many
-- expect: NUL
-- note: concat is never NULL but on a VARIADIC NULL array (concat_internal), in FROM too
SELECT c FROM concat(VARIADIC NULL::text[]) AS c;

-- name: row_with_a_hole_not_null :many
-- expect: NN NN NN NN
-- note: r is (generate_series, a, [dropped], b, ordinality): its IS NOT NULL skips the
-- dropped attribute (ExecEvalRowNullInt), and one_pair(1) is ROW(1, 'x')
SELECT r.generate_series, r.a, r.b, r.ordinality
FROM ROWS FROM (generate_series(1, 1), fn_from.one_pair(1)) WITH ORDINALITY AS r
WHERE r IS NOT NULL;
