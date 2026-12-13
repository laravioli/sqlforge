-- a 60-column row

-- name: chain_1 :many
-- expect: NN ⊤
WITH s1 AS (SELECT w AS r FROM cmp.wide w) SELECT (s1.r).c1, (s1.r).c2 FROM s1;

-- name: chain_3 :many
-- expect: NN ⊤
WITH s1 AS (SELECT w AS r FROM cmp.wide w), s2 AS (SELECT s1.r FROM s1), s3 AS (SELECT s2.r FROM s2) SELECT (s3.r).c1, (s3.r).c2 FROM s3;

-- name: chain_6 :many
-- expect: NN ⊤
WITH s1 AS (SELECT w AS r FROM cmp.wide w), s2 AS (SELECT s1.r FROM s1), s3 AS (SELECT s2.r FROM s2), s4 AS (SELECT s3.r FROM s3), s5 AS (SELECT s4.r FROM s4), s6 AS (SELECT s5.r FROM s5) SELECT (s6.r).c1, (s6.r).c2 FROM s6;

-- name: view_twice :many
-- expect: NN ⊤
SELECT (a.w).c1, (b.w).c2 FROM cmp.v_wide a, cmp.v_wide b;

-- name: coalesce_two :many
-- expect: NN@cmp.wide
SELECT COALESCE(a, b) FROM cmp.wide a, cmp.wide b;

-- name: agg :many
-- expect: ⊤[NN@cmp.wide]
SELECT array_agg(w) FROM cmp.wide w WHERE w.c2 IS NOT NULL;

-- name: scalar_only :many
-- expect: NN NN
SELECT w.c1, w.c2 FROM cmp.wide w WHERE w.c2 IS NOT NULL;

-- name: chain_12 :many
-- expect: NN ⊤
WITH s1 AS (SELECT w AS r FROM cmp.wide w), s2 AS (SELECT s1.r FROM s1), s3 AS (SELECT s2.r FROM s2), s4 AS (SELECT s3.r FROM s3), s5 AS (SELECT s4.r FROM s4), s6 AS (SELECT s5.r FROM s5), s7 AS (SELECT s6.r FROM s6), s8 AS (SELECT s7.r FROM s7), s9 AS (SELECT s8.r FROM s8), s10 AS (SELECT s9.r FROM s9), s11 AS (SELECT s10.r FROM s10), s12 AS (SELECT s11.r FROM s11) SELECT (s12.r).c1, (s12.r).c2 FROM s12;

-- name: view_4x :many
-- expect: NN ⊤ NN ⊤
SELECT (a.w).c1, (b.w).c2, (c.w).c3, (d.w).c4 FROM cmp.v_wide a, cmp.v_wide b, cmp.v_wide c, cmp.v_wide d;

-- name: table_4x :many
-- expect: NN ⊤ NN ⊤
SELECT a.c1, b.c2, c.c3, d.c4 FROM cmp.wide a, cmp.wide b, cmp.wide c, cmp.wide d;

-- name: view_rows_returned :many
-- expect: NN@cmp.wide NN@cmp.wide
SELECT a.w, b.w FROM cmp.v_wide a, cmp.v_wide b;
