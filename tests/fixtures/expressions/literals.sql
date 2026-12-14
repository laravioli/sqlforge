-- literals that differ only by case or quoting ('Key' and 'key', $$A$$ and 'a'):
-- two values, never one

-- name: hash_000 :many
-- expect: NN
SELECT v.j AS c FROM (SELECT '{"key": 1}'::jsonb AS j) AS v WHERE v.j ->> 'Key' IS NULL AND v.j ->> 'key' IS NOT NULL;

-- name: hash_001 :many
-- expect: ⊤ ⊤
SELECT NULLIF(t.s2, $$A$$) AS c, NULLIF(t.s2, $$a$$) AS d FROM ext.t;

-- name: hash_002 :many
-- expect: NN
SELECT t.s2 AS c FROM ext.t WHERE NULLIF('a', $$A$$) IS NOT NULL;

-- name: hash_003 :many
-- expect: NUL
-- note: E'\\N' and E'\\n' differ (N, n): the CASE has no branch taken
SELECT CASE WHEN E'\\N' = E'\\n' THEN 1 END AS c;

-- name: hash_004 :many
-- expect: NUL
-- note: the key is 'key': ->> 'Key' is NULL on the one row
SELECT v.j ->> 'Key' AS c FROM (SELECT '{"key": 1}'::jsonb AS j) AS v WHERE v.j ->> 'Key' IS NOT NULL OR v.j ->> 'key' IS NOT NULL;

-- name: hash_005 :many
-- expect: NUL
-- note: the condition holds ('key' is there), and ->> 'Key' is NULL
SELECT CASE WHEN v.j ->> 'Key' IS NOT NULL OR v.j ->> 'key' IS NOT NULL THEN v.j ->> 'Key' ELSE 'x' END AS c FROM (SELECT '{"key": 1}'::jsonb AS j) AS v;
