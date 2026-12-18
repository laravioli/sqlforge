-- arrays: array_agg, ARRAY[...], ARRAY(SELECT), subscripts, slices, ||, array functions
-- written for the functions / aggregates / windows / arrays update; every answer was checked
-- against PostgreSQL's rows on random data sets (see the report)

-- name: r_arr_008 :many
-- expect: NN NN[⊤] NN[NN]
SELECT u.id, array_agg(o.total), array_agg(DISTINCT o.user_id) FROM users u JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: r_arr_007 :many
-- expect: NN NN[⊤] NN[⊤] ⊤[NN]
SELECT u.id, array_agg(o.total), array_agg(o.id), array_agg(o.id ORDER BY o.id DESC) FILTER (WHERE o.id > 0) FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: r_arr_003 :many
-- expect: NN NN[NN@public.orders]
SELECT u.id, array_agg(o) FROM users u JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: r_arr_004 :many
-- expect: NN NN[⊤@public.orders]
SELECT u.id, array_agg(o) FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: r_arr_005 :many
-- expect: NN ⊤[NN@public.orders]
SELECT u.id, array_agg(o) FILTER (WHERE o.id IS NOT NULL) FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: r_arr_016 :many
-- expect: ⊤[NN@public.users]
SELECT array_agg(u) FROM users u;

-- name: r_arr_018 :many
-- expect: NN[NN@public.users]
SELECT array_agg(u) FROM users u GROUP BY u.manager_id;

-- name: r_arr_019 :many
-- expect: NN[NN]
SELECT array_agg(u.id) FROM users u GROUP BY u.manager_id HAVING count(*) > 1;

-- name: r_arr_020 :many
-- expect: ⊤[NN]
SELECT array_agg(u.email) FROM users u WHERE u.email IS NOT NULL;

-- name: r_fn_168 :many
-- expect: NN NN[NN]
-- note: this engine: no element claim for array_agg OVER (...)
SELECT o.id, array_agg(o.id) OVER (PARTITION BY o.user_id) FROM orders o;

-- name: r_arr_040 :many
-- expect: NN[⊤@public.users] NN[NN] NN[⊤]
SELECT ARRAY[u, NULL], ARRAY[u.id, 1], ARRAY[u.email] FROM users u;

-- name: r_arr_041 :many
-- expect: NN[⊥] NN[⊥] NUL[⊥]
-- note: constants: the arrays are empty or NULL, so no element ever comes (corrected 2026-12-17, was NN[NN@public.users] NN[NN] NUL[⊥])
SELECT '{}'::users[], ARRAY[]::int[], NULL::int[];

-- name: r_arr_042 :many
-- expect: NN[⊤]
SELECT '{1,NULL}'::int[];

-- name: r_arr_035 :many
-- expect: NN[⊤] ⊤[⊤] ⊤
SELECT t.tags, t.ids, t.tags[1] FROM teams t;

-- name: r_arr_036 :many
-- expect: NN[⊤] NN[⊤] NN[⊤]
SELECT t.tags[1:2], t.tags[:1], t.tags[t.id:] FROM teams t;

-- name: r_arr_103 :many
-- expect: NN[⊤] NN
SELECT t.ids, t.ids[1] FROM teams t WHERE t.ids[1] IS NOT NULL;

-- name: r_array_remove_null :many
-- expect: NN[NN]
-- note: this engine: no element claim for array_remove(a, NULL)
SELECT array_remove(t.tags, NULL) FROM teams t;

-- name: r_array_append_tags :many
-- expect: NN[⊤]
SELECT array_append(p.tags, 'x') FROM products p;

-- name: r_array_append_lit :many
-- expect: NN[NN]
-- note: this engine: no element claim for array_append
SELECT array_append(ARRAY[1], 2);

-- name: r_concat_arrays :many
-- expect: NN[⊤]
SELECT ARRAY[1] || t.ids FROM teams t;

-- name: r_concat_elem :many
-- expect: NN[NN]
-- note: this engine: no element claim for array || element
SELECT ARRAY[1] || 2;

-- name: r_string_to_array :many
-- expect: NN[NN]
-- note: this engine: no element claim for string_to_array
SELECT string_to_array(u.name, ',') FROM users u;

-- name: r_unnest_lit :many
-- expect: NN
SELECT unnest(ARRAY[1, 2]);

-- name: r_unnest_tags :many
-- expect: ⊤
SELECT unnest(p.tags) FROM products p;

-- name: r_coalesce_agg :many
-- expect: NN[NN]
SELECT COALESCE(array_agg(o.id) FILTER (WHERE o.id > 1), '{}') FROM orders o GROUP BY o.user_id;

-- name: r_array_agg_filter_nn :many
-- expect: ⊤[NN]
SELECT array_agg(u.email) FILTER (WHERE u.email IS NOT NULL) FROM users u GROUP BY u.manager_id;

-- name: r_array_remove_agg :many
-- expect: NN[NN]
-- note: this engine: no element claim for array_remove(a, NULL)
SELECT array_remove(array_agg(u.email), NULL) FROM users u GROUP BY u.manager_id;

-- name: r_append_literal_null :many
-- expect: NN[⊤]
-- note: the array operand is a literal holding NULL: its elements come from its text
SELECT array_append('{1,NULL}', 2) AS a;

-- name: r_append_literal :many
-- expect: NN[NN]
-- note: this engine: no element claim for array_append
SELECT array_append('{1,2}', 3) AS a;

-- name: r_prepend_literal_null :many
-- expect: NN[⊤]
SELECT array_prepend(0, '{1,NULL}') AS a;

-- name: r_append_param :many
-- expect: NN[⊤]
-- params: '{NULL}'
-- note: $1 IS NOT NULL says nothing of $1's elements
SELECT array_append(:p1::int[], 2) AS a WHERE :p1::int[] IS NOT NULL;

-- name: r_agg_of_arrays :many
-- expect: ⊤[⊤]
-- note: array_agg of int[] values is a 2-D int[]: its elements are the ints, which may be NULL
SELECT array_agg(t.ai) AS a FROM ext.t t WHERE t.ai IS NOT NULL;

-- name: r_array_sub_of_arrays :many
-- expect: NN[⊤]
-- note: ARRAY(SELECT int[] ...) is a 2-D int[] of the inner ints
SELECT ARRAY(SELECT t.ai FROM ext.t t WHERE t.ai IS NOT NULL) AS a;

-- name: r_concat_null_array_elem :many
-- expect: NN[⊤]
-- note: int[] || int is array_append: never NULL, even on a NULL array ({i})
-- note: this engine: array || a NULL element may be NULL for it
SELECT t.ai || t.i AS a FROM ext.t t WHERE t.ai IS NULL;

-- name: r_concat_null_both :many
-- expect: NN[NUL]
-- note: NULL::int[] || NULL::int is {NULL}, not NULL (found by fuzzing); element claims never say always NULL
-- note: this engine: array || a NULL element may be NULL for it
SELECT t.ai || length(NULL::text) AS a FROM ext.t t WHERE t.ai IS NULL;
