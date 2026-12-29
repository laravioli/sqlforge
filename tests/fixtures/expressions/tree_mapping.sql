-- how the engine reads PostgreSQL's tree where it differs from the text as written: columns
-- and fields by number, constants by type, NULL tests on rows, the casts PostgreSQL adds,
-- CASE x WHEN, set operations one level down, a join's own columns; on schema tree_map
-- (db/tree_mapping.sql)

-- name: holes_after_drop :many
-- expect: ⊤ NN
-- note: maybe and sure are columns 3 and 4: the dropped column 2 keeps its number
SELECT h.maybe, h.sure FROM tree_map.holes h;

-- name: fields_after_drop :many
-- expect: ⊤ ⊤ ⊤ NN
-- note: b is the type's attribute 3, its dropped attribute 2 keeps its number
SELECT (p.p).b, (p.sure).b, (p.p).a, p.sure FROM tree_map.pairs p;

-- name: row_of_type_not_null :many
-- expect: NN
-- note: ROW(1, 'x')::pair holds a NULL for the dropped attribute, which is no field: the
-- row IS NOT NULL
SELECT 1 AS c WHERE ROW(1, 'x')::tree_map.pair IS NOT NULL;

-- name: composite_constant_is_null :many
-- expect: NN
-- note: a constant of a composite type with every field NULL IS NULL
SELECT 1 AS c WHERE '(,)'::tree_map.pair IS NULL;

-- name: row_not_distinct_from_null :many
-- expect: ⊥
-- note: x IS NOT DISTINCT FROM NULL tests x itself (argisrow false), which is a row
SELECT 1 AS c WHERE ROW(NULL, NULL)::tree_map.pair IS NOT DISTINCT FROM NULL;

-- name: row_distinct_from_null :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL, NULL)::tree_map.pair IS DISTINCT FROM NULL;

-- name: varchar_as_text :many
-- expect: NN NN
-- note: nick, a varchar, is relabelled text in both: a cast that runs nothing
SELECT CASE WHEN n.id > 0 THEN n.nick ELSE 'x'::text END, COALESCE(n.full_name, n.nick)
FROM tree_map.names n;

-- name: case_simple :many
-- expect: NN ⊤
-- note: each WHEN is x = v; 1 WHEN 1 is taken
SELECT CASE 1 WHEN 1 THEN 'a' ELSE NULL END, CASE n.id WHEN 2 THEN 'a' END
FROM tree_map.names n;

-- name: set_operation_reads_outer :many
-- expect: NN
-- note: each side of the UNION is a subquery one level below the UNION's query: n is two
-- levels up from it
SELECT x.v FROM tree_map.names n, LATERAL (SELECT n.nick AS v UNION SELECT n.nick) x;

-- name: join_using_columns :many
-- expect: NN NN
-- note: id is the join's merged column, a column of the join's own item
SELECT id, a.nick FROM tree_map.names a JOIN tree_map.holes b USING (id);

-- name: join_alias_columns :many
-- expect: NN ⊤ NN
-- note: read through the join's alias: columns of the join's own item
SELECT j.nick, j.maybe, j.id FROM (tree_map.names a JOIN tree_map.holes b USING (id)) AS j;

-- name: full_join_merged :many
-- expect: NN ⊤ ⊤
-- note: a FULL JOIN's merged column is COALESCE(a.id, b.id): one side is always there
SELECT id, a.nick, b.sure FROM tree_map.names a FULL JOIN tree_map.holes b USING (id);

-- name: join_row_after_a_drop :many
-- expect: NN
-- note: joined's join lost y after the view was stored: its row is (x, z), both NOT NULL,
-- so j IS NOT NULL holds on every row (flatten_join_alias_vars leaves y out)
-- witness: INSERT INTO tree_map.join_left (x) VALUES (1); INSERT INTO tree_map.join_right (z) VALUES (2)
SELECT v.x FROM tree_map.joined v;
