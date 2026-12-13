-- window functions and aggregates over frames
-- written for the functions / aggregates / windows / arrays update; every answer was checked
-- against PostgreSQL's rows on random data sets (see the report)

-- name: w_fn_161 :many
-- expect: NN NN NN
SELECT o.id, row_number() OVER (ORDER BY o.id), rank() OVER (PARTITION BY o.user_id ORDER BY o.total) FROM orders o;

-- name: w_fn_163 :many
-- expect: NN ⊤
SELECT o.id, sum(o.total) OVER (PARTITION BY o.user_id) FROM orders o;

-- name: w_fn_164 :many
-- expect: NN NN
SELECT o.id, sum(o.total) OVER (PARTITION BY o.user_id ORDER BY o.id) FROM orders o WHERE o.total IS NOT NULL;

-- name: w_fn_165 :many
-- expect: NN NN
SELECT o.id, max(o.id) OVER (ORDER BY o.placed) FROM orders o;

-- name: w_fn_166 :many
-- expect: NN ⊤ ⊤
SELECT o.id, lag(o.total) OVER (ORDER BY o.id), lead(o.id) OVER (ORDER BY o.id) FROM orders o;

-- name: w_fn_167 :many
-- expect: NN NN
SELECT o.id, first_value(o.id) OVER (PARTITION BY o.user_id ORDER BY o.id) FROM orders o;

-- name: w_fn_169 :many
-- expect: NN ⊤
SELECT o.id, sum(o.total) OVER (ORDER BY o.id ROWS BETWEEN 1 PRECEDING AND 1 PRECEDING) FROM orders o WHERE o.total IS NOT NULL;

-- name: w_fn_172 :many
-- expect: NN ⊤
SELECT o.id, last_value(o.note) OVER (ORDER BY o.id) FROM orders o;

-- name: w_fn_173 :many
-- expect: NN
SELECT last_value(o.note) OVER (ORDER BY o.id) FROM orders o WHERE o.note IS NOT NULL;

-- name: w_fn_174 :many
-- expect: ⊤ NN ⊤
SELECT lag(o.id) OVER (ORDER BY o.id), lag(o.id, 1, 0) OVER (ORDER BY o.id), lag(o.id, 1, o.total) OVER (ORDER BY o.id) FROM orders o;

-- name: w_fn_175 :many
-- expect: NUL
SELECT lead(o.id, NULL::int, 0) OVER () FROM orders o;

-- name: w_fn_176 :many
-- expect: ⊤ ⊤
SELECT nth_value(o.id, 2) OVER (ORDER BY o.id), first_value(o.id) OVER (ORDER BY o.id ROWS BETWEEN 1 PRECEDING AND 1 PRECEDING) FROM orders o;

-- name: w_fn_171 :many
-- expect: NN NN
SELECT o.user_id, sum(count(*)) OVER () FROM orders o GROUP BY o.user_id;

-- name: w_fn_177 :many
-- expect: NN ⊤
SELECT o.user_id, first_value(max(o.note)) OVER (ORDER BY o.user_id) FROM orders o GROUP BY o.user_id;

-- name: w_fn_178 :many
-- expect: NN
SELECT first_value(u.name) OVER w FROM users u WINDOW w AS (ORDER BY u.id);

-- name: w_count_over :many
-- expect: NN
SELECT count(*) OVER () FROM orders o;

-- name: w_ntile_null :many
-- expect: NUL
SELECT ntile(NULL::int) OVER () FROM orders o;

-- name: w_exclude_current :many
-- expect: ⊤
SELECT max(o.id) OVER (ORDER BY o.id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW EXCLUDE CURRENT ROW) FROM orders o;

-- name: w_following_frame :many
-- expect: ⊤
SELECT max(o.id) OVER (ORDER BY o.id ROWS BETWEEN 1 FOLLOWING AND 2 FOLLOWING) FROM orders o;

-- name: w_range_offsets :many
-- expect: NN
-- note: this engine: a RANGE frame with offsets may be empty for it
SELECT max(o.id) OVER (ORDER BY o.id RANGE BETWEEN 1 PRECEDING AND 1 FOLLOWING) FROM orders o;

-- name: w_filter_over :many
-- expect: NN ⊤
SELECT count(*) FILTER (WHERE o.total > 0) OVER (), max(o.id) FILTER (WHERE o.total > 0) OVER () FROM orders o;

-- name: w_case_current_row :many
-- expect: ⊤
SELECT CASE WHEN o.note IS NOT NULL THEN max(o.note) OVER () END FROM orders o;

-- name: w_case_elements :many
-- expect: ⊤[⊤]
SELECT CASE WHEN o.note IS NOT NULL THEN array_agg(o.note) OVER () END FROM orders o;
