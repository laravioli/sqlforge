-- WITH queries: each read where an RTE_CTE names it (ctename, ctelevelsup counts the queries
-- up to the one that defines it), a fresh row of it at each reading; on schema tree_map
-- (db/tree_mapping.sql)

-- name: cte_filtered :many
-- expect: NN
WITH c AS (SELECT n.full_name FROM tree_map.names n WHERE n.full_name IS NOT NULL)
SELECT c.full_name FROM c;

-- name: cte_read_twice :many
-- expect: NN ⊤
-- note: two readings of one WITH query are two rows of it
WITH c AS (SELECT n.nick, n.full_name FROM tree_map.names n)
SELECT a.nick, b.full_name FROM c a, c b;

-- name: cte_reads_cte :many
-- expect: NN ⊤
-- note: b reads a, defined one level up from b's query
WITH a AS (SELECT n.nick, n.full_name FROM tree_map.names n), b AS (SELECT * FROM a)
SELECT b.nick, b.full_name FROM b;

-- name: cte_two_levels_up :many
-- expect: NN
-- note: a, read in the subquery's WITH query, is defined two levels up from it
WITH a AS (SELECT n.nick FROM tree_map.names n)
SELECT s.nick FROM (WITH b AS (SELECT a.nick FROM a) SELECT b.nick FROM b) s;

-- name: cte_in_sublink :many
-- expect: ⊤
-- note: the scalar subquery may have no row
WITH a AS (SELECT n.nick FROM tree_map.names n)
SELECT (SELECT a.nick FROM a LIMIT 1);

-- name: cte_column_names :many
-- expect: NN ⊤
WITH c (x, y) AS (SELECT n.nick, n.full_name FROM tree_map.names n)
SELECT c.x, c.y FROM c;

-- name: cte_in_set_operation :many
-- expect: NN
-- note: each arm of the UNION reads c, defined one level up, on the UNION's query
WITH c AS (SELECT n.nick FROM tree_map.names n)
SELECT c.nick FROM c UNION ALL SELECT c.nick FROM c;

-- name: cte_reads_outer_row :many
-- expect: NN ⊤
-- note: c reads n, two queries up from c's query (the LATERAL subquery's, then the query
-- around it)
SELECT s.nick, s.full_name
FROM tree_map.names n, LATERAL (WITH c AS (SELECT n.nick, n.full_name) SELECT * FROM c) s;

-- name: cte_reads_filtered_outer_row :many
-- expect: NN
-- note: c reads the row of n the WHERE keeps
SELECT s.full_name
FROM tree_map.names n, LATERAL (WITH c AS (SELECT n.full_name) SELECT * FROM c) s
WHERE n.full_name IS NOT NULL;

-- name: cte_reads_outer_row_twice :many
-- expect: NN NN
-- note: both readings of c read the same row of n
SELECT s.x, s.y
FROM tree_map.names n,
    LATERAL (WITH c AS (SELECT n.full_name AS f) SELECT a.f AS x, b.f AS y FROM c a, c b) s
WHERE n.full_name IS NOT NULL;

-- name: cte_reads_middle_level :many
-- expect: NUL
-- note: c reads u, two queries up from c's query (v's, then s's), not t at the top
SELECT s.y
FROM (VALUES (1)) t(a),
    LATERAL (SELECT v.y FROM (VALUES (NULL::int)) u(b),
        LATERAL (WITH c AS (SELECT u.b AS y) SELECT y FROM c) v) s;

-- name: cte_reads_sibling_in_subquery :many
-- expect: NN NUL
-- note: b reads the a beside it in s's WITH, not the top query's a
WITH a AS (SELECT 1 AS x)
SELECT a.x, s.x
FROM a, (WITH a AS (SELECT NULL::int AS x), b AS (SELECT x FROM a) SELECT x FROM b) s;
