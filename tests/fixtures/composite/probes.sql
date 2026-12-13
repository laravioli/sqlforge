-- stored rows through CASE, COALESCE, UNION, LEFT JOIN; whole rows of subqueries

-- name: pstored_000 :many
-- expect: ⊤@fz.weird
SELECT CASE WHEN u."my col" > 0 THEN u ELSE NULL END AS r FROM fz.weird u;

-- name: pstored_001 :many
-- expect: ⊤@fz.weird
SELECT CASE WHEN u."my col" > 0 THEN u ELSE NULL::fz.weird END AS r FROM fz.weird u;

-- name: pstored_002 :many
-- expect: NN
-- note: ROW(NULL, 'x') is no row of fz.weird ("my col" is NOT NULL)
SELECT CASE WHEN u."my col" > 0 THEN u ELSE ROW(NULL, 'x')::fz.weird END AS r FROM fz.weird u;

-- name: pstored_003 :many
-- expect: NN@fz.weird
SELECT CASE WHEN u."my col" > 0 THEN u ELSE v END AS r FROM fz.weird u, fz.weird v;

-- name: pstored_004 :many
-- expect: NN@fz.weird
SELECT COALESCE(u, NULL) AS r FROM fz.weird u;

-- name: pstored_005 :many
-- expect: NN@fz.weird
SELECT u AS r FROM fz.weird u;

-- name: pstored_006 :many
-- expect: ⊤@fz.weird
SELECT u AS r FROM fz.weird u UNION ALL SELECT NULL;

-- name: pstored_007 :many
-- expect: NUL
SELECT v AS r FROM fz.weird u LEFT JOIN fz.weird v ON false;

-- name: smoke_000 :many
-- expect: ⊤
SELECT ((s.r).p).home FROM (SELECT t AS r FROM fz.t) s;

-- name: smoke_001 :many
-- expect: NN
SELECT (s.r).id FROM (SELECT t AS r FROM fz.t) s;

-- name: smoke_002 :many
-- expect: ⊤
SELECT (s.r).p FROM (SELECT t AS r FROM fz.t) s;

-- name: smoke_003 :many
-- expect: ⊤
SELECT (t.p).name FROM fz.t;

-- name: smoke_004 :many
-- expect: NN ⊤
SELECT id, x FROM fz.t;

-- name: smoke_005 :many
-- expect: NN@fz.t
SELECT s.r FROM (SELECT t AS r FROM fz.t) s;

-- name: smoke_006 :many
-- expect: NN
SELECT t.id FROM fz.t WHERE t.x IS NOT NULL;

-- name: merge_000 :many
-- expect: ⊤
SELECT (s.p).a FROM (SELECT '(,)' AS p UNION ALL SELECT ROW(1, 'x')::ext.pair) s;

-- name: merge_001 :many
-- expect: NN
-- note: '(,)' is ROW(NULL, NULL), a value
SELECT s.p FROM (SELECT '(,)' AS p UNION ALL SELECT ROW(1, 'x')::ext.pair) s WHERE s.p IS NULL;
