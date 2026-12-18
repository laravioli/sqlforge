-- human-written queries of the functions update: built-in and user functions, operators, casts,
-- aggregates (FILTER, WITHIN GROUP, count's facts), windows, set-returning functions in FROM and
-- in the select list, LATERAL, arrays. Answers by hand (chapter 9, pg_proc), checked on the data
-- sets; ext's user functions are on the path (ext.t is t)
-- search_path: ext, public

-- name: hf_lower_upper :many
-- expect: NN ⊤
SELECT lower(u.name), upper(u.email) FROM public.users u;

-- name: hf_length_round :many
-- expect: NN ⊤
SELECT length(p.title), round(p.price, 1) FROM public.products p;

-- name: hf_coalesce_lower :many
-- expect: NN
SELECT coalesce(lower(u.bio), '') FROM public.users u;

-- name: hf_where_lower_sets :many
-- expect: NN
-- witness: INSERT INTO public.users (id, name, bio) VALUES (1, 'n', 'x')
SELECT u.bio FROM public.users u WHERE lower(u.bio) = 'x';

-- name: hf_where_length_sets :many
-- expect: NN
-- witness: INSERT INTO public.users (id, name, bio) VALUES (1, 'n', 'abcd')
SELECT u.bio FROM public.users u WHERE length(u.bio) > 3;

-- name: hf_concat_never :many
-- expect: NN NN
SELECT concat(u.bio, u.email), concat_ws(',', u.bio, u.email) FROM public.users u;

-- name: hf_concat_ws_null_sep :many
-- expect: NUL
SELECT concat_ws(u.bio, 'a', 'b') FROM public.users u WHERE u.bio IS NULL;

-- name: hf_format :many
-- expect: NN
SELECT format('%s-%s', u.bio, u.age) FROM public.users u;

-- name: hf_nullif_maybe :many
-- expect: ⊤
SELECT nullif(u.name, '') FROM public.users u;

-- name: hf_greatest_least :many
-- expect: NN ⊤
SELECT greatest(u.age, 0), least(u.age, u.manager_id) FROM public.users u;

-- name: hf_date_trunc_epoch :many
-- note: date_trunc and extract(epoch) of an infinite timestamp are infinite, not NULL
-- expect: NN NN
SELECT date_trunc('day', o.placed), extract(epoch FROM o.placed) FROM public.orders o;

-- name: hf_extract_month_infinity :many
-- note: extract(month FROM 'infinity') is NULL
-- expect: ⊤
SELECT extract(month FROM o.placed) FROM public.orders o;

-- name: hf_to_char_infinity :many
-- expect: ⊤
SELECT to_char(o.placed, 'YYYY-MM') FROM public.orders o;

-- name: hf_cast_date_time :many
-- note: ::date of infinity is infinity; ::time of it is NULL
-- expect: NN ⊤
SELECT o.placed::date, o.placed::time FROM public.orders o;

-- name: hf_now_family :many
-- expect: NN NN NN
SELECT now(), current_date, clock_timestamp() FROM public.orders o;

-- name: hf_make_interval_where :many
-- expect: NN ⊤
SELECT make_interval(0, 0, 0, u.age), make_interval(0, 0, 0, u.manager_id) FROM public.users u WHERE u.age IS NOT NULL;

-- name: hf_numbers_set :many
-- expect: NN NN NN
SELECT abs(o.total), sign(o.total), ceil(o.total) FROM public.orders o WHERE o.total IS NOT NULL;

-- name: hf_regexp_replace_split_part :many
-- note: split_part gives '' for a missing field
-- expect: NN NN
SELECT regexp_replace(u.name, 'a', 'b'), split_part(u.name, ' ', 2) FROM public.users u;

-- name: hf_substring_forms :many
-- note: substring FROM a pattern is NULL without a match
-- expect: NN ⊤
-- witness: INSERT INTO public.users (id, name) VALUES (1, 'a12')
SELECT substring(u.name FROM 2 FOR 3), substring(u.name FROM '[0-9]+') FROM public.users u;

-- name: hf_regexp_match_groups :many
-- note: an optional group that matched nothing is a NULL element
-- expect: ⊤[⊤]
SELECT regexp_match(u.name, '(a)(b)?') FROM public.users u;

-- name: hf_string_to_array :many
-- note: without a null_string, no element is NULL
-- expect: NN[NN]
-- note: no rule for the elements of string_to_array (none is NULL without a null_string)
SELECT string_to_array(u.name, ',') FROM public.users u;

-- name: hf_array_to_string_cardinality :many
-- note: array_length of an empty array is NULL, cardinality 0
-- expect: NN NN ⊤
SELECT array_to_string(p.tags, ','), cardinality(p.tags), array_length(p.tags, 1) FROM public.products p;

-- name: hf_array_append_cat :many
-- expect: NN[⊤] ⊤[⊤]
SELECT array_append(p.tags, 'x'), array_cat(po.tags, po.tags) FROM public.products p, public.posts po;

-- name: hf_jsonb_build_object :many
-- expect: NN
SELECT jsonb_build_object('id', u.id, 'bio', u.bio) FROM public.users u;

-- name: hf_json_arrow :many
-- expect: ⊤
-- witness: INSERT INTO app.users (id, email, settings) VALUES (1, 'a@x', '{"theme": "dark"}')
SELECT u.settings -> 'theme' FROM app.users u;

-- name: hf_to_jsonb_row :many
-- expect: NN NN
SELECT to_jsonb(u), row_to_json(u) FROM public.users u;

-- name: hf_jsonb_typeof :many
-- expect: NN
SELECT jsonb_typeof(pr.settings) FROM public.profiles pr;

-- name: hf_num_nulls_typeof :many
-- expect: NN NN NN
SELECT num_nulls(u.bio, u.age), num_nonnulls(u.bio), pg_typeof(u.bio) FROM public.users u;

-- name: hf_md5 :many
-- expect: NN ⊤
SELECT md5(u.name), md5(u.bio) FROM public.users u;

-- name: hf_concat_operator :many
-- expect: ⊤ NN
SELECT u.name || ' ' || u.bio, u.name || ' <' || u.name || '>' FROM public.users u;

-- name: hf_arithmetic :many
-- expect: ⊤ NN
SELECT o.total * 2 + 1, o.id % 3 FROM public.orders o;

-- name: hf_division_nullif :many
-- expect: NN ⊤
SELECT -o.total, o.total / nullif(o.id, 0) FROM public.orders o WHERE o.total IS NOT NULL;

-- name: hf_at_time_zone :many
-- expect: NN
SELECT o.placed AT TIME ZONE 'UTC' FROM public.orders o;

-- name: hf_interval_arith :many
-- expect: NN
SELECT coalesce(o.shipped_at, o.placed) - o.placed FROM public.orders o;

-- name: ha_plain :many
-- note: no GROUP BY: one row even for no input, max and min NULL then
-- expect: NN NN ⊤ ⊤
SELECT count(*), count(u.bio), max(u.id), min(u.bio) FROM public.users u;

-- name: ha_grouped :many
-- expect: ⊤ NN NN ⊤
SELECT u.mood, max(u.id), min(u.name), sum(u.age) FROM public.users u GROUP BY u.mood;

-- name: ha_plain_where :many
-- expect: ⊤
SELECT max(u.bio) FROM public.users u WHERE u.bio IS NOT NULL;

-- name: ha_having_count_value :many
-- note: count(bio) > 0: some row has bio, so max(bio) is set
-- expect: NN
SELECT max(u.bio) FROM public.users u GROUP BY u.id HAVING count(u.bio) > 0;

-- name: ha_filter :many
-- expect: NN ⊤
SELECT count(*) FILTER (WHERE u.bio IS NULL), max(u.id) FILTER (WHERE u.bio IS NULL) FROM public.users u;

-- name: ha_array_agg_grouped :many
-- expect: ⊤ NN[NN]
SELECT u.mood, array_agg(u.id ORDER BY u.id) FROM public.users u GROUP BY u.mood;

-- name: ha_array_agg_filter_plain :many
-- expect: ⊤[NN]
SELECT array_agg(u.bio) FILTER (WHERE u.bio IS NOT NULL) FROM public.users u;

-- name: ha_string_agg :many
-- expect: ⊤
SELECT string_agg(u.name, ', ') FROM public.users u;

-- name: ha_string_agg_grouped :many
-- expect: ⊤ NN ⊤
SELECT u.mood, string_agg(u.name, ', ' ORDER BY u.name), string_agg(u.bio, ', ') FROM public.users u GROUP BY u.mood;

-- name: ha_bool_aggs_plain :many
-- expect: ⊤ ⊤ ⊤
SELECT bool_and(o.total > 0), bool_or(o.note IS NULL), every(o.id > 0) FROM public.orders o;

-- name: ha_bool_aggs_grouped :many
-- expect: NN NN NN ⊤
SELECT o.user_id, bool_or(o.note IS NULL), every(o.id > 0), bool_and(o.total > 0) FROM public.orders o GROUP BY o.user_id;

-- name: ha_avg_sum_filter :many
-- expect: NN ⊤ ⊤
SELECT o.user_id, avg(o.total), sum(o.total) FILTER (WHERE o.total > 0) FROM public.orders o GROUP BY o.user_id;

-- name: ha_distinct :many
-- expect: NN ⊤
SELECT count(DISTINCT o.user_id), max(DISTINCT o.status) FROM public.orders o;

-- name: ha_group_by_expression :many
-- expect: ⊤ NN
SELECT p.tags[1], max(p.id) FROM public.products p GROUP BY p.tags[1];

-- name: ha_percentile_cont :many
-- expect: ⊤
SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY o.total) FROM public.orders o GROUP BY o.user_id;

-- name: ha_percentile_disc_grouped :many
-- expect: NN NN
SELECT o.user_id, percentile_disc(0.5) WITHIN GROUP (ORDER BY o.id) FROM public.orders o GROUP BY o.user_id;

-- name: ha_percentile_null_fraction :many
-- note: a NULL fraction gives NULL
-- expect: NUL
SELECT percentile_cont(NULL::float8) WITHIN GROUP (ORDER BY o.id) FROM public.orders o GROUP BY o.user_id;

-- name: ha_mode_plain :many
-- expect: ⊤
SELECT mode() WITHIN GROUP (ORDER BY o.status) FROM public.orders o;

-- name: ha_mode_filter :many
-- expect: NN ⊤
SELECT o.user_id, mode() WITHIN GROUP (ORDER BY o.status) FILTER (WHERE o.total > 0) FROM public.orders o GROUP BY o.user_id;

-- name: ha_case_count_zero :many
-- note: count(*) = 0 exactly when there is no row, so max(id) is set on the other branch
-- expect: NN
SELECT CASE WHEN count(*) = 0 THEN 0 ELSE max(o.id) END FROM public.orders o;

-- name: ha_having_count_not_zero :many
-- expect: NN
SELECT max(o.total) FROM public.orders o HAVING count(o.total) <> 0;

-- name: ha_having_max_shares :many
-- expect: NN NN
SELECT max(o.total), min(o.total) FROM public.orders o HAVING max(o.total) IS NOT NULL;

-- name: ha_having_min_sum :many
-- expect: NN
SELECT sum(o.total) FROM public.orders o GROUP BY o.user_id HAVING min(o.total) IS NOT NULL;

-- name: ha_having_filter_not_shared :many
-- expect: ⊤ NN
-- witness: INSERT INTO public.orders (user_id, status, total) VALUES (1, 'paid', 5)
SELECT max(o.total) FILTER (WHERE o.status = 'paid'), min(o.total) FROM public.orders o GROUP BY o.user_id HAVING max(o.total) IS NOT NULL;

-- name: ha_user_aggregate :many
-- note: app.median: a user's aggregate (its final function may give NULL)
-- expect: NN ⊤
SELECT count(*), app.median(o.total) FROM app.orders o;

-- name: ha_json_aggs_plain :many
-- expect: ⊤ ⊤
SELECT json_agg(u.id), jsonb_object_agg(u.id, u.bio) FROM public.users u;

-- name: ha_json_aggs_grouped :many
-- expect: ⊤ NN NN
SELECT u.mood, json_agg(u.bio), jsonb_object_agg(u.id, u.bio) FROM public.users u GROUP BY u.mood;

-- name: hw_ranks :many
-- expect: NN NN NN
SELECT row_number() OVER (), rank() OVER (ORDER BY u.id), dense_rank() OVER w FROM public.users u WINDOW w AS (PARTITION BY u.mood ORDER BY u.name);

-- name: hw_partition_aggregates :many
-- expect: NN NN
SELECT count(*) OVER (PARTITION BY u.mood), max(u.id) OVER (PARTITION BY u.mood) FROM public.users u;

-- name: hw_partition_current_row :many
-- note: the partition holds the current row, whose bio is set
-- expect: NN
SELECT max(u.bio) OVER (PARTITION BY u.mood) FROM public.users u WHERE u.bio IS NOT NULL;

-- name: hw_frame_may_be_empty :many
-- expect: ⊤
SELECT max(u.bio) OVER (ORDER BY u.id ROWS BETWEEN 1 FOLLOWING AND 2 FOLLOWING) FROM public.users u WHERE u.bio IS NOT NULL;

-- name: hw_lag_lead_default :many
-- expect: ⊤ NN
SELECT lag(u.id) OVER (ORDER BY u.id), lead(u.id, 1, 0) OVER (ORDER BY u.id) FROM public.users u;

-- name: hw_first_last_value :many
-- expect: NN ⊤
SELECT first_value(u.name) OVER (PARTITION BY u.mood ORDER BY u.id), last_value(u.bio) OVER (ORDER BY u.id) FROM public.users u;

-- name: hw_nth_value :many
-- expect: ⊤
SELECT nth_value(u.name, 2) OVER (ORDER BY u.id) FROM public.users u;

-- name: hw_running_sum :many
-- expect: NN
SELECT sum(o.total) OVER (PARTITION BY o.user_id ORDER BY o.placed) FROM public.orders o WHERE o.total IS NOT NULL;

-- name: hw_array_agg_partition :many
-- expect: NN[NN]
SELECT array_agg(o.id) OVER (PARTITION BY o.user_id) FROM public.orders o;

-- name: hw_count_avg_all :many
-- expect: NN ⊤
SELECT count(o.total) OVER (), avg(o.total) OVER () FROM public.orders o;

-- name: hw_ntile_dist :many
-- expect: NN NN NN
SELECT ntile(4) OVER (ORDER BY o.id), percent_rank() OVER (ORDER BY o.id), cume_dist() OVER (ORDER BY o.id) FROM public.orders o;

-- name: hs_unnest_select_list :many
-- expect: NN ⊤
SELECT u.id, unnest(u.tags) FROM app.users u;

-- name: hs_generate_series_select_list :many
-- expect: NN NN
SELECT generate_series(1, 3), u.id FROM app.users u;

-- name: hs_generate_series_from :many
-- expect: NN
SELECT g.n FROM generate_series(1, 10) AS g(n);

-- name: hs_unnest_literal_null :many
-- expect: ⊤
SELECT x FROM unnest(ARRAY[1, 2, NULL]) AS v(x);

-- name: hs_unnest_literal :many
-- expect: NN
SELECT x FROM unnest(ARRAY[1, 2]) AS v(x);

-- name: hs_ordinality :many
-- expect: NN NN
SELECT v.x, v.n FROM unnest(ARRAY['a', 'b']) WITH ORDINALITY AS v(x, n);

-- name: hs_jsonb_each :many
-- note: a JSON null is the jsonb value 'null', not NULL
-- expect: NN NN
SELECT e.key, e.value FROM public.profiles pr, jsonb_each(pr.settings) AS e;

-- name: hs_jsonb_each_text :many
-- note: as text, a JSON null is NULL
-- expect: NN ⊤
SELECT e.key, e.value FROM public.profiles pr, jsonb_each_text(pr.settings) AS e;

-- name: hs_jsonb_object_keys_alias_only :many
-- expect: NN
SELECT k FROM public.profiles pr, jsonb_object_keys(pr.settings) AS k;

-- name: hs_jsonb_object_keys_column :many
-- expect: NN
SELECT x.k FROM public.profiles pr, jsonb_object_keys(pr.settings) AS x(k);

-- name: hs_jsonb_array_elements :many
-- expect: NN
SELECT a.j FROM public.posts po, jsonb_array_elements(po.links) AS a(j);

-- name: hs_regexp_split_to_table :many
-- expect: NN
SELECT s.part FROM public.users u, regexp_split_to_table(u.name, ' ') AS s(part);

-- name: hs_string_to_table :many
-- note: without a null_string, no value is NULL; the engine has no rule for string_to_table
-- expect: NN
-- note: no rule for string_to_table's values
SELECT w.part FROM public.users u, string_to_table(u.bio, ',') AS w(part);

-- name: hs_string_to_table_null_delimiter :many
-- note: not STRICT: a NULL delimiter splits into characters, so u.bio IS NULL rows are kept; no value is NULL
-- expect: ⊤ NN
-- note: no rule for string_to_table's values
SELECT u.bio, string_to_table(u.name, u.bio) FROM public.users u;

-- name: hs_cross_join_lateral_unnest :many
-- expect: NN ⊤
SELECT u.id, t.tag FROM app.users u CROSS JOIN LATERAL unnest(u.tags) AS t(tag);

-- name: hs_left_join_lateral_unnest :many
-- expect: NN ⊤
SELECT u.id, t.tag FROM app.users u LEFT JOIN LATERAL unnest(u.tags) AS t(tag) ON true;

-- name: hs_user_srf_lateral :many
-- note: app.user_orders RETURNS TABLE (id, total): its body reads orders.id, NOT NULL
-- expect: NN ⊤
-- note: a user function's body is not read
SELECT o.id, o.total FROM app.users u CROSS JOIN LATERAL app.user_orders(u.id) AS o;

-- name: lateral_fn_star :many
-- expect: NN NN ⊤ NN ⊤ NN ⊤ ⊤ ⊤[⊤] NN ⊤
SELECT * FROM app.users u CROSS JOIN LATERAL app.user_orders(u.id) AS o;

-- name: lateral_fn_unqualified :many
-- expect: NN ⊤
SELECT email, total FROM app.users u CROSS JOIN LATERAL app.user_orders(u.id) AS o;

-- name: hs_user_srf_setof_table :many
-- note: app.recent_orders RETURNS SETOF app.orders: rows of orders by its body
-- expect: NN
-- note: a user function's body is not read: its rows are values of app.orders, no NOT NULL holds on them
SELECT r.id FROM app.recent_orders(30) AS r WHERE r.total IS NOT NULL;

-- name: hs_user_srf_returns_table :many
-- expect: NN ⊤
-- note: a user function's body is not read
SELECT x.a, x.b FROM us_table(3) AS x;

-- name: hu_strict_null_arg :many
-- expect: NUL
SELECT uf_strict(t.i) FROM t WHERE t.i IS NULL;

-- name: hu_strict_may_null :many
-- expect: ⊤
SELECT uf_strict(t.i2) FROM t;

-- name: hu_strict_where_sets_arg :many
-- expect: NN
SELECT t.i FROM t WHERE uf_strict(t.i) IS NOT NULL;

-- name: hu_lax_where_keeps_arg :many
-- expect: ⊤
SELECT t.i FROM t WHERE uf_lax(t.i) IS NOT NULL;

-- name: hu_immutable_same_call :many
-- expect: NN
SELECT uf_lax(t.i) FROM t WHERE uf_lax(t.i) IS NOT NULL;

-- name: hu_volatile_same_call :many
-- expect: ⊤
SELECT uf_vol(t.i) FROM t WHERE uf_vol(t.i) IS NOT NULL;

-- name: hu_stable_same_call :many
-- note: STABLE: the same result for the same arguments within one statement (38.7)
-- expect: NN
SELECT uf_stable(t.i) FROM t WHERE uf_stable(t.i) IS NOT NULL;

-- name: hu_two_args_strict :many
-- expect: NUL
SELECT uf_two(t.i, t.s) FROM t WHERE t.s IS NULL;

-- name: hu_default_null :many
-- note: uf_default(a, b DEFAULT NULL) is STRICT: called with one argument, b is NULL
-- expect: NUL
-- note: defaults are not read: the STRICT rule sees the written arguments only
SELECT uf_default(t.i) FROM t WHERE t.i IS NOT NULL;

-- name: hu_variadic_values :many
-- expect: ⊤
SELECT uf_variadic(t.i, t.i2) FROM t;

-- name: hu_variadic_null_array :many
-- note: f(VARIADIC NULL) passes a NULL array: STRICT gives NULL
-- expect: NUL
-- note: f(VARIADIC NULL): the STRICT rule reads the elements' arguments, not the array
SELECT uf_variadic(VARIADIC t.ai) FROM t WHERE t.ai IS NULL;

-- name: hu_composite_strict :many
-- expect: NUL
SELECT uf_pair(t.i) FROM t WHERE t.i IS NULL;

-- name: hu_composite_field :many
-- expect: ⊤
SELECT (uf_pair(t.i2)).a FROM t;

-- name: hu_out_params_from :many
-- note: uf_out's body gives x as a: set for a set argument
-- expect: NN ⊤
-- note: a user function's body is not read
SELECT o.a, o.b FROM t, uf_out(t.i2) AS o;

-- name: hu_qualified_call :many
-- expect: NUL
SELECT ext.uf_strict(t.i) FROM t WHERE t.i IS NULL;

-- name: hu_user_aggregate_plain :many
-- expect: NN ⊤
SELECT count(*), ua_sum(t.i) FROM t;

-- name: hu_user_aggregate_initcond :many
-- note: ua_lax starts from 0 and adds with coalesce: never NULL
-- expect: NN
-- note: a user aggregate's INITCOND and state function are not read
SELECT ua_lax(t.i) FROM t GROUP BY t.id;

-- name: hu_nested_strict :many
-- expect: NUL
SELECT uf_strict(uf_strict(t.i)) FROM t WHERE t.i IS NULL;

-- name: hu_coalesce_user :many
-- expect: NN
SELECT coalesce(uf_strict(t.i), 0) FROM t;

-- name: hu_case_on_user_bool :many
-- expect: NN
SELECT CASE WHEN uf_bool(t.i) THEN 1 ELSE 0 END FROM t;

-- name: hu_where_user_bool :many
-- expect: NN
SELECT t.i FROM t WHERE uf_bool(t.i);

-- name: hu_polymorphic :many
-- note: uf_poly returns its argument
-- expect: NN
-- note: a user function's body is not read
SELECT uf_poly(t.i2) FROM t;

-- name: hc_casts :many
-- expect: ⊤ NN
-- witness: INSERT INTO ext.t (id, i2, s2, nr, i, s) VALUES (1, 0, 'x', '[1,2)', NULL, '12'), (2, 0, 'x', '[1,2)', 5, '34')
SELECT t.i::text, t.s::int FROM t WHERE t.s ~ '^[0-9]{1,6}$';

-- name: hc_literals :many
-- expect: NN NUL NN
SELECT '1'::int, NULL::int, CAST(t.i2 AS bigint) FROM t;

-- name: hc_user_cast :many
-- note: CREATE CAST (int AS ext.pair) runs ext_shadow.int_to_pair, NULL above 1: casts are global
-- expect: ⊤
SELECT t.i::ext.pair FROM t WHERE t.i IS NOT NULL;

-- name: hc_row_cast :many
-- expect: NN NN
SELECT ROW(t.i, t.s)::ext.pair, (ROW(t.i2, t.s2)::ext.pair).a FROM t;

-- name: hr_array_literals :many
-- expect: NN[⊤] NN[NN]
SELECT ARRAY[t.i, t.i2], ARRAY[t.i2, 1] FROM t;

-- name: hr_array_subquery :many
-- expect: NN[NN] NN[NN]
SELECT ARRAY(SELECT x.id FROM ext.u x), ARRAY(SELECT x.i FROM ext.u x WHERE x.i IS NOT NULL) FROM t;

-- name: hr_subscript_in_bounds :many
-- note: index 1 of a two-element array is never out of bounds
-- expect: NN
-- note: a subscript may be out of bounds: bounds aren't compared
SELECT (ARRAY[t.i2, 2])[1] FROM t;

-- name: hr_subscript_where :many
-- expect: NN
SELECT t.ai[1] FROM t WHERE t.ai[1] IS NOT NULL;

-- name: hr_slice :many
-- note: a slice out of bounds is '{}', not NULL
-- expect: NN[⊤]
SELECT t.ai[1:2] FROM t WHERE t.ai IS NOT NULL;

-- name: hr_coalesce_array :many
-- expect: NN[⊤]
SELECT coalesce(t.ai, '{}') FROM t;

-- name: hr_unnest_array_literal :many
-- expect: NN
SELECT unnest(ARRAY[t.i2]) FROM t;

-- name: hp_pg_catalog_qualified :many
-- expect: NN NUL
-- note: sqlglot keeps a qualified call plain (pg_catalog.lower stays Anonymous): the engine's rules are keyed by sqlglot's nodes
SELECT pg_catalog.lower(t.s2), pg_catalog.upper(t.s) FROM t WHERE t.s IS NULL;

-- name: hv_random :many
-- expect: NN ⊤
SELECT random(), t.i FROM t WHERE random() > 0.5;
