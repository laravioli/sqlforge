-- count(*) and count(x) are never NULL: 0 over no row (findings2 O5); the other aggregates
-- stay maybe NULL until the function work

-- name: count_star :many
-- expect: NN
SELECT count(*) AS n FROM pz.t;

-- name: count_column :many
-- expect: NN
SELECT count(t.a) AS n FROM pz.t t;

-- name: count_grouped :many
-- expect: NN NN
SELECT t.c, count(t.a) AS n FROM pz.t t GROUP BY t.c;

-- name: count_filter :many
-- expect: NN
SELECT count(*) FILTER (WHERE t.a > 0) AS n FROM pz.t t;

-- name: count_window_empty_frame :many
-- expect: NN
-- note: the last row's frame (the row after it) is empty: 0
SELECT count(t.a) OVER (ORDER BY t.id ROWS BETWEEN 1 FOLLOWING AND 1 FOLLOWING) AS n
FROM pz.t t;

-- name: sum_stays_maybe :many
-- expect: ⊤
-- note: sum over no row is NULL
SELECT sum(t.c) AS s FROM pz.t t;
