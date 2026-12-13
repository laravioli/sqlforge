-- literals that differ only by case or quoting ('Key' and 'key', $$A$$ and 'a'):
-- two values, never one

-- name: hash_000 :many
SELECT v.j AS c FROM (SELECT '{"key": 1}'::jsonb AS j) AS v WHERE v.j ->> 'Key' IS NULL AND v.j ->> 'key' IS NOT NULL;

-- name: hash_001 :many
SELECT NULLIF(t.s2, $$A$$) AS c, NULLIF(t.s2, $$a$$) AS d FROM ext.t;

-- name: hash_002 :many
SELECT t.s2 AS c FROM ext.t WHERE NULLIF('a', $$A$$) IS NOT NULL;

-- name: hash_003 :many
SELECT CASE WHEN E'\\N' = E'\\n' THEN 1 END AS c;

-- name: hash_004 :many
SELECT v.j ->> 'Key' AS c FROM (SELECT '{"key": 1}'::jsonb AS j) AS v WHERE v.j ->> 'Key' IS NOT NULL OR v.j ->> 'key' IS NOT NULL;

-- name: hash_005 :many
SELECT CASE WHEN v.j ->> 'Key' IS NOT NULL OR v.j ->> 'key' IS NOT NULL THEN v.j ->> 'Key' ELSE 'x' END AS c FROM (SELECT '{"key": 1}'::jsonb AS j) AS v;
