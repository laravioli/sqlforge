-- aggregates: some row (max, sum...), any row (array_agg), never NULL (count), FILTER, WITHIN GROUP
-- written for the functions / aggregates / windows / arrays update; every answer was checked
-- against PostgreSQL's rows on random data sets (see the report)

-- name: a_funcs_101 :many
-- expect: NN NN
SELECT o.user_id, max(o.shipped_at) FROM app.orders o GROUP BY o.user_id HAVING max(o.shipped_at) IS NOT NULL;

-- name: a_fn_049 :many
-- expect: NN ⊤
-- witness: INSERT INTO orders (user_id, total) VALUES (1, NULL), (1, NULL), (1, NULL)
SELECT o.user_id, max(o.total) FROM orders o GROUP BY o.user_id HAVING count(*) > 2;

-- name: a_fn_051 :many
-- expect: NN NN
SELECT o.user_id, sum(o.total) FROM orders o GROUP BY o.user_id HAVING sum(o.total) > 100;

-- name: a_max_grouped :many
-- expect: NN
SELECT max(o.id) FROM orders o GROUP BY o.user_id;

-- name: a_max_plain :many
-- expect: ⊤
SELECT max(o.id) FROM orders o;

-- name: a_count_where_false :many
-- expect: NN
SELECT count(*) FROM orders o WHERE false;

-- name: a_min_shares_max :many
-- expect: NN
SELECT min(o.total) FROM orders o GROUP BY o.user_id HAVING max(o.total) IS NOT NULL;

-- name: a_max_filter :many
-- expect: ⊤
SELECT max(o.id) FILTER (WHERE o.id > 1) FROM orders o GROUP BY o.user_id;

-- name: a_stddev_samp :many
-- expect: ⊤
SELECT stddev_samp(o.id) FROM orders o GROUP BY o.user_id;

-- name: a_stddev_pop :many
-- expect: NN
-- note: this engine: stddev_pop is not among its aggregates
SELECT stddev_pop(o.id) FROM orders o GROUP BY o.user_id;

-- name: a_string_agg :many
-- expect: NN
SELECT string_agg(u.name, ',') FROM users u GROUP BY u.manager_id;

-- name: a_bool_and :many
-- expect: NN
SELECT bool_and(x.b1) FROM cmp.t1 x GROUP BY x.k;

-- name: a_percentile_cont :many
-- expect: ⊤
SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY o.total) FROM orders o;

-- name: a_mode_grouped :many
-- expect: NN
SELECT mode() WITHIN GROUP (ORDER BY o.id) FROM orders o GROUP BY o.user_id;

-- name: a_rank_hypothetical :many
-- expect: NN
-- note: this engine: hypothetical-set aggregates are not among its aggregates
SELECT rank(1) WITHIN GROUP (ORDER BY o.id) FROM orders o;

-- name: a_plain_where_false :many
-- expect: NUL NN
SELECT max(o.id), count(*) FROM orders o WHERE false;

-- name: a_sum_where_nn_grouped :many
-- expect: NN
SELECT sum(o.total) FROM orders o WHERE o.total IS NOT NULL GROUP BY o.status;

-- name: a_avg_left_join :many
-- expect: NN ⊤
SELECT u.id, avg(o.total) FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: a_count_left_join :many
-- expect: NN NN
SELECT u.id, count(o.id) FROM users u LEFT JOIN orders o ON o.user_id = u.id GROUP BY u.id;

-- name: a_max_key_case :many
-- expect: NN
SELECT CASE WHEN max(o.total) IS NULL THEN 0 ELSE min(o.total) END FROM orders o GROUP BY o.user_id;

-- name: a_having_no_group :many
-- expect: NN NN
SELECT count(*), max(o.id) FROM app.orders o HAVING count(*) > 0;
