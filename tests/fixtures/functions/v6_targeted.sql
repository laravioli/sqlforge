-- targeted queries of the v6 session (DECISIONS.md): the risky parts of what changed, half on the
-- feature, half on the code around it. Answers by hand, checked on the data sets (test_expect)

-- name: win_partitions_apart :many
-- note: two windows over different partitions read different rows: max over c's partition may be set
-- note: while min over d's is NULL. v5 shared "no row contributes" between them and claimed NN
-- expect: ⊤
SELECT CASE WHEN max(t1.a) OVER (PARTITION BY t1.c) IS NULL THEN 1 ELSE min(t1.a) OVER (PARTITION BY t1.d) END FROM pz.t1;

-- name: win_same_partition_shares :many
-- note: the same partition: max(a) and min(a) are NULL together
-- expect: NN
SELECT CASE WHEN max(t1.a) OVER (PARTITION BY t1.c) IS NULL THEN 1 ELSE min(t1.a) OVER (PARTITION BY t1.c) END FROM pz.t1;

-- name: win_order_apart :many
-- note: ORDER BY sets the default frame to the rows up to the current one: not the whole partition
-- expect: NN
-- note: the ELSE is taken when max(a) up to the current row is not NULL: some row of the partition has an a, so min(a) over the whole partition is not NULL (corrected 2026-12-17, was ⊤)
SELECT CASE WHEN max(t1.a) OVER (ORDER BY t1.id) IS NULL THEN 1 ELSE min(t1.a) OVER () END FROM pz.t1;

-- name: win_order_apart_2 :many
-- expect: ⊤
SELECT CASE WHEN max(t1.a) OVER () IS NULL THEN 1 ELSE min(t1.a) OVER (ORDER BY t1.id) END FROM pz.t1;

-- name: win_group_apart :many
-- note: max(a) reads the group (NULL for the group of NULL a), min(a) OVER () every group
-- expect: ⊤
SELECT CASE WHEN min(t1.a) OVER () IS NULL THEN 1 ELSE max(t1.a) END FROM pz.t1 GROUP BY t1.a;

-- name: win_named_shares :many
-- expect: NN
SELECT CASE WHEN max(t1.a) OVER w IS NULL THEN 1 ELSE min(t1.a) OVER w END FROM pz.t1 WINDOW w AS (PARTITION BY t1.c);

-- name: win_named_apart :many
-- expect: ⊤
SELECT CASE WHEN max(t1.a) OVER w IS NULL THEN 1 ELSE min(t1.a) OVER (PARTITION BY t1.d) END FROM pz.t1 WINDOW w AS (PARTITION BY t1.c);

-- name: win_frame_without_order :many
-- note: a frame of its own may have no row, ORDER BY or not: both NULL for the last rows
-- expect: ⊤ ⊤
SELECT max(t1.a) OVER (ROWS BETWEEN 1 FOLLOWING AND 2 FOLLOWING), max(t1.b) OVER (ROWS BETWEEN 1 FOLLOWING AND 2 FOLLOWING) FROM pz.t1;
