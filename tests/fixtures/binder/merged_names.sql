-- the output name of a merged USING column inside an expression. PostgreSQL names id::text
-- after the column written (FigureColname on the ColumnRef): id. An engine that writes a FULL
-- JOIN's merged column as COALESCE before naming the item calls it coalesce, so the outer s.id
-- is not found and the statement is refused (every column ⊤: sound, imprecise).
-- search_path: cmp, public

-- name: full_join_merged_column_in_a_cast :many
-- note: id is NOT NULL on both sides: each row of a FULL JOIN has at least one real side, so
-- COALESCE(t1.id, t2.id) is never NULL
-- expect: NN
SELECT s.id FROM (SELECT id::text FROM t1 FULL JOIN t2 USING (id)) AS s;

-- name: full_join_merged_nullable_column_in_a_cast :many
-- note: k may be NULL on both sides: the merged column may be NULL
-- expect: ⊤
SELECT s.k FROM (SELECT k::text FROM t1 FULL JOIN t2 USING (k)) AS s;
