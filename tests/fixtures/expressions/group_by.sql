-- GROUP BY: each output row is a group of input rows, its grouped expressions read through
-- PostgreSQL 18's grouping item (RTE_GROUP), a column of a grouped key's table read as is;
-- on schema tree_map (db/tree_mapping.sql)

-- name: grouped_filtered :many
-- expect: NN
-- note: the WHERE keeps no NULL full_name: no group has one
SELECT n.full_name FROM tree_map.names n WHERE n.full_name IS NOT NULL GROUP BY n.full_name;

-- name: grouped_nullable :many
-- expect: ⊤
-- note: the NULLs are a group of their own
SELECT n.full_name FROM tree_map.names n GROUP BY n.full_name;

-- name: grouped_by_key :many
-- expect: NN ⊤ NN
-- note: label and note depend on the grouped primary key: read as the table's columns
SELECT k.label, k.note, k.id FROM tree_map.keyed k GROUP BY k.id;

-- name: grouped_expression :many
-- expect: NN
-- note: the grouped expression is nick relabelled text
SELECT n.nick::text FROM tree_map.names n GROUP BY n.nick::text;

-- name: grouped_outer_join :many
-- expect: ⊤ NN
-- note: h.sure is padded by the LEFT JOIN: its group may be NULL
SELECT h.sure, n.nick FROM tree_map.names n LEFT JOIN tree_map.holes h ON h.id = n.id
GROUP BY h.sure, n.nick;

-- name: grouped_no_row :many
-- expect: ⊥
-- note: no input row: no group, so no row (unlike a plain aggregate)
SELECT n.nick FROM tree_map.names n WHERE n.id IS NULL GROUP BY n.nick;
