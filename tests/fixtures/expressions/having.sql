-- HAVING keeps the groups it holds on (H.60): its predicate ANDed on the group's row, read as
-- a WHERE is; a plain aggregate's one group is filtered even with no input row

-- name: having_aggregate_not_null :many
-- expect: NN NN
-- note: max(a) IS NOT NULL keeps the groups with a value
SELECT t.g, max(t.a) AS m FROM pz.t t GROUP BY t.g HAVING max(t.a) IS NOT NULL;

-- name: having_plain_aggregate :many
-- expect: NN
SELECT max(t.a) AS m FROM pz.t t HAVING max(t.a) IS NOT NULL;

-- name: having_true_no_input_row :many
-- expect: NUL
-- note: no input row: the one group, max NULL, kept by HAVING true
SELECT max(t.a) AS m FROM pz.t t WHERE false HAVING true;

-- name: having_drops_the_empty_group :many
-- expect: ⊥
-- note: no input row: max is NULL, and HAVING drops the one group
SELECT max(t.a) AS m FROM pz.t t WHERE false HAVING max(t.a) IS NOT NULL;

-- name: having_grouped_column :many
-- expect: NN NN
SELECT t.a, count(*) AS n FROM pz.t t GROUP BY t.a HAVING t.a IS NOT NULL;

-- name: having_count_only :many
-- expect: NN
-- note: HAVING without GROUP BY makes one group; count(*) > 0 keeps it only over rows
SELECT 1 AS one FROM pz.t t HAVING count(*) > 0;

-- name: having_comparison :many
-- expect: NN NN
-- note: > is strict: a kept group has a sum
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, a) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr, 11)
SELECT t.g, sum(t.a) AS s FROM pz.t t GROUP BY t.g HAVING sum(t.a) > 10;
