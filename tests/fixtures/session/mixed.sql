-- realistic queries mixing the new features with the old ones
-- written for the functions / aggregates / windows / arrays update; every answer was checked
-- against PostgreSQL's rows on random data sets (see the report)

-- name: m_coalesce_sum :many
-- expect: NN NN
SELECT o.user_id, COALESCE(sum(o.total), 0) FROM orders o GROUP BY o.user_id;

-- name: m_count_distinct :many
-- expect: NN
SELECT count(DISTINCT o.buyer_id) FROM orders o;

-- name: m_count_filter :many
-- expect: NN NN
SELECT o.status, count(*) FILTER (WHERE o.total > 100) FROM orders o GROUP BY o.status;

-- name: m_sum_filter_nn :many
-- expect: ⊤
SELECT sum(o.total) FILTER (WHERE o.total IS NOT NULL) FROM orders o GROUP BY o.user_id;

-- name: m_avg_grouped_by_itself :many
-- expect: ⊤ ⊤
SELECT o.total, avg(o.total) FROM orders o GROUP BY o.total;

-- name: m_avg_grouped_by_itself_nn :many
-- expect: NN NN
SELECT o.total, avg(o.total) FROM orders o WHERE o.total IS NOT NULL GROUP BY o.total;

-- name: m_round_avg :many
-- expect: ⊤
SELECT round(avg(o.total), 2) FROM orders o GROUP BY o.user_id;

-- name: m_count_gt_zero :many
-- expect: NN NN
SELECT count(o.note) > 0, max(o.note) IS NULL FROM orders o;

-- name: m_case_on_count :many
-- expect: NN
SELECT CASE WHEN count(*) > 0 THEN max(o.id) END FROM orders o GROUP BY o.user_id;

-- name: m_cte_count_left :many
-- expect: NN ⊤ NN
WITH c AS (SELECT o.user_id AS user_id, count(*) AS n FROM orders o GROUP BY o.user_id) SELECT u.id, c.n, COALESCE(c.n, 0) FROM users u LEFT JOIN c ON c.user_id = u.id;

-- name: m_top_per_group :many
-- expect: NN NN
SELECT x.id, x.rn FROM (SELECT o.id AS id, row_number() OVER (PARTITION BY o.user_id ORDER BY o.placed DESC) AS rn FROM orders o) x WHERE x.rn = 1;

-- name: m_distinct_names :many
-- expect: NN
SELECT DISTINCT u.name FROM users u;

-- name: m_string_agg_distinct :many
-- expect: ⊤ NN
SELECT u.manager_id, string_agg(DISTINCT u.name, ', ') FROM users u GROUP BY u.manager_id;

-- name: m_generate_series :many
-- expect: NN
SELECT generate_series(1, 3);

-- name: m_post_comment_count :many
-- expect: NN NN NN
SELECT p.id, p.title, (SELECT count(*) FROM comments c WHERE c.post_id = p.id) AS n FROM posts p;

-- name: m_max_placed_per_user :many
-- expect: NN NN
SELECT u.id, max(o.placed) FROM users u JOIN orders o ON o.buyer_id = u.id GROUP BY u.id;

-- name: m_max_placed_left :many
-- expect: NN ⊤
SELECT u.id, max(o.placed) FROM users u LEFT JOIN orders o ON o.buyer_id = u.id GROUP BY u.id;

-- name: m_lower_in_group_key :many
-- expect: NN NN
SELECT lower(u.name), count(*) FROM users u GROUP BY lower(u.name);

-- name: m_array_agg_order_nn :many
-- expect: NN NN[NN]
SELECT o.user_id, array_agg(o.id ORDER BY o.placed) FROM orders o GROUP BY o.user_id;

-- name: m_window_running_total :many
-- expect: NN ⊤
SELECT o.id, sum(o.total) OVER (PARTITION BY o.user_id ORDER BY o.placed ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) FROM orders o;

-- name: m_window_count_running :many
-- expect: NN NN
SELECT o.id, count(o.note) OVER (ORDER BY o.id) FROM orders o;

-- name: m_lead_default_text :many
-- expect: NN
SELECT lead(u.name, 1, '') OVER (ORDER BY u.id) FROM users u;
