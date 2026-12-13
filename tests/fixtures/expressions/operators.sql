-- operators, CASE and scalar subqueries a parser once read wrong

-- name: glot_000 :many
SELECT (SELECT 1) FROM pz.a ORDER BY 1;

-- name: glot_001 :many
SELECT 2 BETWEEN SYMMETRIC 2 AND 1;

-- name: glot_002 :many
SELECT CASE WHEN FALSE THEN 1 ELSE (SELECT 2) END FROM pz.a;

-- name: glot_003 :many
SELECT CASE WHEN TRUE THEN (SELECT 1) ELSE (SELECT 2) END FROM pz.a;

-- name: glot_004 :many
SELECT CASE WHEN a.x > 0 THEN a.y WHEN TRUE THEN 2 END FROM pz.a;

-- name: glot_005 :many
SELECT CAST(a.id AS TEXT) || 'x' AS c FROM pz.a;

-- name: glot_006 :many
SELECT a.id FROM pz.a WHERE NOT (a.g > ALL ('{}'::int[]));

-- name: glot_007 :many
SELECT a.id FROM pz.a WHERE a.id BETWEEN SYMMETRIC 2 AND a.y;

-- name: glot_008 :many
SELECT a.s ^@ 'a' FROM pz.a;

-- name: glot_009 :many
SELECT a.x = 1 IS TRUE FROM pz.a;

-- name: glot_010 :many
SELECT a.x > ALL (ARRAY[1, 2]) FROM pz.a;

-- name: glot_011 :many
SELECT like(a.s, 'a%') FROM pz.a;

-- name: glot_012 :many
SELECT regexp_like(a.s, 'A', 'i') FROM pz.a;

-- name: glot_013 :many
SELECT to_tsvector(a.s) @@ to_tsquery('x') FROM pz.a;
