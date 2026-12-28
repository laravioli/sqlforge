-- window functions (feature 2): a window function's NULL is its C code's (the built-ins
-- file, windowfuncs.c); an aggregate over a window is an aggregate over its frame, the
-- current row standing for it when the frame holds it (row_is_in_frame: not when it starts
-- after the current row, ends before it, or excludes it). "No row has x NULL" is read on
-- the rows the window reads: those the WHERE keeps

-- name: ranking :many
-- expect: NN NN NN NN NN NN
SELECT row_number() OVER w, rank() OVER w, dense_rank() OVER w, percent_rank() OVER w,
       cume_dist() OVER w, count(*) OVER w
FROM pz.t t WINDOW w AS (PARTITION BY t.g ORDER BY t.id);

-- name: first_value_not_null :many
-- expect: NN NN
-- note: the default frame holds the current row, and no row has c NULL: its first and last rows have c
SELECT first_value(t.c) OVER (PARTITION BY t.g ORDER BY t.id),
       last_value(t.c) OVER (PARTITION BY t.g ORDER BY t.id)
FROM pz.t t;

-- name: first_value_nullable :many
-- expect: ⊤
SELECT first_value(t.a) OVER (ORDER BY t.id) FROM pz.t t;

-- name: first_value_where :many
-- expect: NN
-- note: the window reads the rows the WHERE keeps: none has a NULL
SELECT first_value(t.a) OVER (ORDER BY t.id) FROM pz.t t WHERE t.a IS NOT NULL;

-- name: window_in_any_test :many
-- expect: NN
-- note: the window function sits in x = ANY (SELECT ...)'s test, read by its own evaluator: two values, and false on no row
SELECT first_value(t.c) OVER (ORDER BY t.id) = ANY (SELECT u.id FROM pz.u u) FROM pz.t t;

-- name: window_in_case_test :many
-- expect: NN
-- note: the window function sits in CASE x WHEN's test, read by its own evaluator
SELECT CASE t.c WHEN first_value(t.c) OVER (ORDER BY t.id) THEN 'first' ELSE 'other' END
FROM pz.t t;

-- name: first_value_frame_after :many
-- expect: ⊤
-- note: a frame that starts after the current row is empty on the last row
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr), (2, 2, 'x', true, ROW(1, 'y')::pz.pr), (3, 3, 'x', true, ROW(1, 'y')::pz.pr)
SELECT first_value(t.c) OVER (ORDER BY t.id ROWS BETWEEN 1 FOLLOWING AND 2 FOLLOWING)
FROM pz.t t;

-- name: sum_frames :many
-- expect: NN ⊤ ⊤ ⊤ NN NN
-- note: sum(c) over a frame that holds the current row has c; one that ends before it, or excludes it (EXCLUDE CURRENT ROW, EXCLUDE GROUP), may be empty; EXCLUDE TIES keeps it; count is 0 over an empty frame
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr), (2, 2, 'x', true, ROW(1, 'y')::pz.pr), (3, 3, 'x', true, ROW(1, 'y')::pz.pr)
SELECT sum(t.c) OVER (ORDER BY t.id ROWS 2 PRECEDING),
       sum(t.c) OVER (ORDER BY t.id ROWS BETWEEN 2 PRECEDING AND 1 PRECEDING),
       sum(t.c) OVER (ORDER BY t.id ROWS BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING
                      EXCLUDE CURRENT ROW),
       sum(t.c) OVER (ORDER BY t.id ROWS BETWEEN CURRENT ROW AND 1 FOLLOWING EXCLUDE GROUP),
       sum(t.c) OVER (ORDER BY t.id ROWS BETWEEN CURRENT ROW AND 1 FOLLOWING EXCLUDE TIES),
       count(t.c) OVER (ORDER BY t.id ROWS BETWEEN 2 PRECEDING AND 1 PRECEDING)
FROM pz.t t;

-- name: moving_aggregate :many
-- expect: ⊤ NN
-- note: moving_sum's plain implementation starts from 0, its moving one from no state; a frame whose head moves runs the moving one (initialize_peragg): NULL when the frame's a are all NULL. A frame from UNBOUNDED PRECEDING runs the plain one: 0. The engine follows that choice: the first frame may run either, and the two disagree (unknown); the second runs the plain one
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT intro_fn.moving_sum(t.a) OVER (ORDER BY t.id ROWS BETWEEN CURRENT ROW AND 1 FOLLOWING),
       intro_fn.moving_sum(t.a) OVER (ORDER BY t.id ROWS UNBOUNDED PRECEDING)
FROM pz.t t;

-- name: moving_forced :many
-- expect: ⊤
-- note: forced_sum is moving_sum whose moving implementation is forced (FINALFUNC_MODIFY = READ_WRITE, MFINALFUNC_MODIFY = READ_ONLY): initialize_peragg runs it on every frame, from UNBOUNDED PRECEDING too, so the first row is NULL when its a is. Read by the plain implementation, it would never be NULL
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT intro_fn.forced_sum(t.a) OVER (ORDER BY t.id ROWS UNBOUNDED PRECEDING) FROM pz.t t;

-- name: lag_lead :many
-- expect: ⊤ NN ⊤ NN
-- note: lag(x) is NULL on the partition's first row; lag(x, n, d) gives d outside it: never NULL when n, d and x aren't
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr), (2, 2, 'x', true, ROW(1, 'y')::pz.pr)
SELECT lag(t.c) OVER (ORDER BY t.id), lag(t.c, 1, 0) OVER (ORDER BY t.id),
       lead(t.c, 1, t.a) OVER (ORDER BY t.id), lead(t.c, 2, -1) OVER (ORDER BY t.id)
FROM pz.t t;

-- name: lag_nullable_value :many
-- expect: ⊤
-- note: lag(x, n, d) is x on the row n before: a NULL there gives NULL, though n and d aren't
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr), (2, 2, 'x', true, ROW(1, 'y')::pz.pr)
SELECT lag(t.a, 1, 0) OVER (ORDER BY t.id) FROM pz.t t;

-- name: first_value_another_row :many
-- expect: ⊤
-- note: first_value(a) is a on the frame's first row, not on this one: this row's a may be a value where it is NULL
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, a) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr, NULL), (2, 2, 'x', true, ROW(1, 'y')::pz.pr, 5)
SELECT CASE WHEN t.a IS NULL THEN 0 ELSE first_value(t.a) OVER (ORDER BY t.id) END AS r FROM pz.t t;

-- name: moving_implementation_unread :many
-- expect: NN
-- note: the frame holds the current row, whose g isn't NULL. The engine reads bool_and as unknown over a window: the moving implementation a frame may run (bool_accum, bool_alltrue) has a final function, which the catalog doesn't decide
SELECT bool_and(t.g) OVER (ORDER BY t.id ROWS 1 PRECEDING) FROM pz.t t;

-- name: ntile_param :many
-- expect: ⊤
-- params: 3
-- note: ntile(n) is NULL when n is
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr)
-- witness_params: NULL
SELECT ntile(:n) OVER (ORDER BY t.id) FROM pz.t t;

-- name: ntile_nth_value :many
-- expect: NN ⊤
-- note: nth_value(x, 2) is NULL on a frame of one row
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr), (2, 2, 'x', true, ROW(1, 'y')::pz.pr)
SELECT ntile(2) OVER (ORDER BY t.id), nth_value(t.c, 2) OVER (ORDER BY t.id) FROM pz.t t;

-- name: window_filter_no_row :many
-- expect: ⊤ ⊤ NN
-- note: the frame holds the current row, but a FILTER may skip it and every row before it, false (c > 0) or NULL (a > 0): sum NULL, count 0
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, -1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT sum(t.c) FILTER (WHERE t.c > 0) OVER (ORDER BY t.id),
       sum(t.c) FILTER (WHERE t.a > 0) OVER (ORDER BY t.id),
       count(*) FILTER (WHERE t.c > 0) OVER (ORDER BY t.id)
FROM pz.t t;

-- name: window_filter_passes :many
-- expect: NN NN
-- note: the frame holds the current row, which passes these FILTERs (true; c > 0, which the WHERE keeps): it brings sum its c
SELECT sum(t.c) FILTER (WHERE true) OVER (ORDER BY t.id),
       sum(t.c) FILTER (WHERE t.c > 0) OVER (ORDER BY t.id)
FROM pz.t t WHERE t.c > 0;

-- name: window_filter_frame_after :many
-- expect: ⊤
-- note: a frame that starts after the current row is empty on the last row, whatever the FILTER
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT sum(t.c) FILTER (WHERE true) OVER (ORDER BY t.id ROWS BETWEEN 1 FOLLOWING AND 1 FOLLOWING)
FROM pz.t t;

-- name: window_over_filtered_aggregate :many
-- expect: NN ⊤
-- note: max(c) FILTER (WHERE c > 0) is NULL on a group with no positive c, and the window sums those over every group: NULL when all are
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, -1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT t.g, sum(max(t.c) FILTER (WHERE t.c > 0)) OVER () FROM pz.t t GROUP BY t.g;
