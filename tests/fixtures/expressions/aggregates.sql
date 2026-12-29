-- aggregates (feature 2, findings H.60): over the rows of their group, the row read
-- standing for one of them. With GROUP BY a group has a row; without, a plain aggregate's
-- may have none. NULL when the group has no row, or when no row of it brings a value: its
-- FILTER rejects it, an argument the aggregate needs is NULL (the transition function
-- skips it, nodeAgg.c). The catalog's parts say it for max, count...; the built-ins file
-- for avg, sum(int4), string_agg, array_agg...

-- name: max_grouped :many
-- expect: NN NN ⊤
-- note: a group has a row: max of a NOT NULL column has a value; of a nullable one maybe not
SELECT t.g, max(t.c), max(t.a) FROM pz.t t GROUP BY t.g;

-- name: max_plain :many
-- expect: ⊤ NN
-- note: without GROUP BY the table may be empty: max is NULL, count 0
-- witness:
SELECT max(t.c), count(*) FROM pz.t t;

-- name: max_where_value :many
-- expect: NN NN
-- note: the rows the WHERE keeps have a, so has the one standing for the group
SELECT t.g, max(t.a) FROM pz.t t WHERE t.a IS NOT NULL GROUP BY t.g;

-- name: filter_no_row :many
-- expect: NN ⊤
-- note: a FILTER no row of a group passes leaves max NULL, count 0
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, -1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT count(*) FILTER (WHERE t.c > 0), max(t.c) FILTER (WHERE t.c > 0) FROM pz.t t GROUP BY t.g;

-- name: filter_always_passes :many
-- expect: NN NN NN
-- note: every row passes these FILTERs (c is NOT NULL; true), so the group's row brings max its c, and array_agg a row (its elements may be NULL)
SELECT max(t.c) FILTER (WHERE t.c IS NOT NULL), max(t.c) FILTER (WHERE true),
       array_agg(t.a) FILTER (WHERE true)
FROM pz.t t GROUP BY t.g;

-- name: filter_null_condition :many
-- expect: ⊤ ⊤ NN
-- note: a FILTER that is NULL skips the row as a false one does (ExecBuildAggTrans: EEOP_JUMP_IF_NOT_TRUE): a group whose a are all NULL leaves max NULL, array_agg NULL, count 0
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT max(t.c) FILTER (WHERE t.a > 0), array_agg(t.c) FILTER (WHERE t.a > 0),
       count(t.c) FILTER (WHERE t.a > 0)
FROM pz.t t GROUP BY t.g;

-- name: filter_makes_argument_value :many
-- expect: ⊤
-- note: the rows the FILTER keeps have a, but a group may have none of them
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT max(t.a) FILTER (WHERE t.a IS NOT NULL) FROM pz.t t GROUP BY t.g;

-- name: filter_where_passes :many
-- expect: NN NN
-- note: the WHERE keeps the rows with c > 0 only, so each passes the same FILTER: the group's row brings max its c
SELECT t.g, max(t.c) FILTER (WHERE t.c > 0) FROM pz.t t WHERE t.c > 0 GROUP BY t.g;

-- name: filter_false_plain :many
-- expect: NN NUL
-- note: FILTER (WHERE false) lets no row through: count is 0 and sum NULL on the one row a plain aggregate returns, rows or not
SELECT count(*) FILTER (WHERE false), sum(t.c) FILTER (WHERE false) FROM pz.t t;

-- name: sum_avg_grouped :many
-- expect: NN NN NN ⊤
-- note: sum(int4) and avg(int4) of a NOT NULL column (NULL only without a value: the file), avg(numeric) of a nullable one
SELECT t.g, sum(t.c), avg(t.c), avg(t.n) FROM pz.t t GROUP BY t.g;

-- name: string_agg_grouped :many
-- expect: NN NN ⊤
-- note: string_agg needs its value, not its delimiter: s2 is NOT NULL, s isn't
SELECT t.g, string_agg(t.s2, t.s), string_agg(t.s, ',') FROM pz.t t GROUP BY t.g;

-- name: array_agg_grouped :many
-- expect: NN NN NN
-- note: array_agg and json_agg are NULL over no row only: a group has one, its value NULL or not
SELECT t.g, array_agg(t.a), json_agg(t.s) FROM pz.t t GROUP BY t.g;

-- name: array_agg_plain :many
-- expect: ⊤
-- witness:
SELECT array_agg(t.a) FROM pz.t t;

-- name: distinct_and_order :many
-- expect: NN NN NN
-- note: DISTINCT and ORDER BY inside an aggregate change which rows it reads, not whether one brings a value
SELECT t.g, string_agg(DISTINCT t.s2, ',' ORDER BY t.s2), array_agg(t.a ORDER BY t.id)
FROM pz.t t GROUP BY t.g;

-- name: final_function_decides :many
-- expect: NN ⊤ ⊤
-- note: stddev_samp and var_samp of float8 step from '{0,0,0}' by float8_accum, strict and never NULL; their final function decides, NULL over fewer than two values
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT t.g, stddev_samp(t.c::float8), var_samp(t.c::float8) FROM pz.t t GROUP BY t.g;

-- name: user_aggregates :many
-- expect: NN NN NN NN
-- note: sum_from_zero runs int4pl from 0 (count's shape), largest int4larger from no state (max's): their catalog parts say it. lax_sum's step isn't strict and finished has a final function: never NULL here, but the engine reads no function body and reads them as unknown
SELECT intro_fn.sum_from_zero(t.a), intro_fn.largest(t.c), intro_fn.lax_sum(t.a), intro_fn.finished(t.c)
FROM pz.t t GROUP BY t.g;

-- name: user_aggregate_plain :many
-- expect: NN ⊤
-- note: from 0, never NULL even without a row; from no state, NULL then
-- witness:
SELECT intro_fn.sum_from_zero(t.a), intro_fn.largest(t.c) FROM pz.t t;

-- name: group_by_join :many
-- expect: NN NN NN NN
-- note: H.60: a group has a row, whose placed_at and qty aren't NULL
-- witness: INSERT INTO store.users (id, email, name) VALUES (1, 'a@b.c', 'a'); INSERT INTO store.orders (id, user_id) VALUES (1, 1); INSERT INTO store.products (id, sku, title, price) VALUES (1, 's', 't', 1); INSERT INTO store.order_items (order_id, product_id, qty, unit_price) VALUES (1, 1, 1, 1)
SELECT o.user_id, max(o.placed_at), count(*), avg(oi.qty)
FROM store.orders o JOIN store.order_items oi ON oi.order_id = o.id GROUP BY o.user_id;

-- name: read_twice_case :many
-- expect: NN
-- note: the two max(t.a) are one aggregate, computed once for the group (find_compatible_agg): the ELSE runs where it isn't NULL
SELECT CASE WHEN max(t.a) IS NULL THEN 0 ELSE max(t.a) END AS m FROM pz.t t;

-- name: read_twice_volatile :many
-- expect: ⊤
-- note: an aggregate with a volatile call is computed at each read (find_compatible_agg): the ELSE's max may be NULL where the WHEN's isn't
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) SELECT i, 1, 'x', true, ROW(1, 'y')::pz.pr FROM generate_series(1, 6) i
SELECT CASE WHEN max(CASE WHEN t.id OPERATOR(volatile_ops.<~>) t.c THEN t.c END) IS NULL THEN 0
            ELSE max(CASE WHEN t.id OPERATOR(volatile_ops.<~>) t.c THEN t.c END) END AS m
FROM pz.t t GROUP BY t.id;
