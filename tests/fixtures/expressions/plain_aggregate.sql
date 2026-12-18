-- which queries are one group of all their input rows (a plain aggregate: one row even
-- without an input row) and which keep a row per input row, as PostgreSQL's tree says
-- (hasAggs, havingQual, GROUP BY ()); on schema tree_map (db/tree_mapping.sql)

-- name: filtered_column :many
-- expect: NN
-- note: no aggregate: the WHERE holds on every row
SELECT n.full_name FROM tree_map.names n WHERE n.full_name IS NOT NULL;

-- name: no_row_left :many
-- expect: ⊥
-- note: id is NOT NULL: no row passes the WHERE, and no aggregate makes one
SELECT n.nick FROM tree_map.names n WHERE n.id IS NULL;

-- name: having_without_group :many
-- expect: NN
-- note: HAVING without GROUP BY makes one group, even of no row
SELECT 1 AS c FROM tree_map.names n WHERE n.id IS NULL HAVING true;

-- name: empty_grouping_set :many
-- expect: NN
-- note: GROUP BY () is one group, even of no row
SELECT 1 AS c FROM tree_map.names n WHERE n.id IS NULL GROUP BY ();

-- name: aggregate_without_input :many
-- expect: NUL
-- note: max of no row is NULL, in the one row; names.id is NOT NULL: no row passes the WHERE, and max of no row is NULL (corrected 2026-12-17, was ⊤)
SELECT max(n.id) FROM tree_map.names n WHERE n.id IS NULL;

-- name: aggregate_of_a_subquery :many
-- expect: ⊥
-- note: count is the subquery's aggregate: the outer query keeps no row
SELECT (SELECT count(*) FROM tree_map.holes) AS c FROM tree_map.names n WHERE n.id IS NULL;
