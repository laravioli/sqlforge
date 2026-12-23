-- the hand-written queries of the engine benchmark

-- name: bench_000 :many
-- expect: NN NN ⊤
SELECT t1.id, t1.a, t1.c FROM pz.t1 WHERE t1.a IS NOT NULL;

-- name: bench_001 :many
-- expect: NN ⊤
SELECT t1.id, t2.c FROM pz.t1 LEFT JOIN pz.t2 ON t1.id = t2.id;

-- name: bench_002 :many
-- expect: NN NN
SELECT t1.id, COALESCE(t2.a, t1.b) AS x FROM pz.t1 LEFT JOIN pz.t2 ON t1.id = t2.id;

-- name: bench_003 :many
-- expect: NN ⊤
SELECT t1.id, CASE WHEN t1.a > 0 THEN t1.c ELSE t1.d END AS x FROM pz.t1;

-- name: bench_004 :many
-- expect: NN
SELECT t1.id FROM pz.t1 WHERE t1.a IN (1, 2, 3) AND t1.c LIKE 'a%';

-- name: bench_005 :many
-- expect: NN NN
SELECT t1.id, t1.a FROM pz.t1 WHERE t1.a = ANY (SELECT t2.a FROM pz.t2 WHERE t2.b > 0);

-- name: bench_006 :many
-- expect: NN
SELECT t1.id FROM pz.t1 WHERE EXISTS (SELECT 1 FROM pz.t2 WHERE t2.id = t1.id AND t2.c IS NOT NULL);

-- name: bench_007 :many
-- expect: NN ⊤
SELECT t1.id, (SELECT max(t2.b) FROM pz.t2 WHERE t2.id = t1.id) AS m FROM pz.t1;

-- name: bench_008 :many
-- expect: NN NN
SELECT t1.id, (SELECT count(*) FROM pz.t2 WHERE t2.id = t1.id) AS n FROM pz.t1;

-- name: bench_009 :many
-- expect: NN NN
WITH c AS (SELECT t2.id, t2.a FROM pz.t2 WHERE t2.a IS NOT NULL) SELECT t1.id, c.a FROM pz.t1 JOIN c ON c.id = t1.id;

-- name: bench_010 :many
-- expect: NN NN
SELECT s.id, s.x FROM (SELECT t1.id, t1.a + t1.b AS x FROM pz.t1 WHERE t1.a IS NOT NULL) s;

-- name: bench_011 :many
-- expect: ⊤ NN NN
SELECT t1.a, count(*) AS n, max(t1.b) AS m FROM pz.t1 GROUP BY t1.a;

-- name: bench_012 :many
-- expect: ⊤ NN
SELECT max(t1.a) AS m, count(*) AS n FROM pz.t1;

-- name: bench_013 :many
-- expect: NN NN
SELECT t1.id, row_number() OVER (ORDER BY t1.id) AS r FROM pz.t1;

-- name: bench_014 :many
-- expect: NN
SELECT t1.id FROM pz.t1 UNION SELECT t2.id FROM pz.t2;

-- name: bench_015 :many
-- expect: NN ⊤ NN ⊤
SELECT t1.id, t1.a::text AS a, t1.b::bigint AS b, t1.ts::date AS d FROM pz.t1;

-- name: bench_016 :many
-- expect: NN NN
-- note: p IS NOT NULL: every field of p is not NULL
SELECT t1.id, (t1.p).a AS pa FROM pz.t1 WHERE t1.p IS NOT NULL;

-- name: bench_017 :many
-- expect: NN
SELECT t1.id FROM pz.t1 WHERE t1.p = ROW(1, 2)::pz.pair;

-- name: bench_018 :many
-- expect: NN
SELECT t1.id FROM pz.t1 WHERE (t1.a, t1.b) = (1, 2);

-- name: bench_019 :many
-- expect: NN
SELECT t1.id FROM pz.t1 WHERE (t1.a, t1.b) IN ((1, 2), (3, 4));

-- name: bench_020 :many
-- expect: NN ⊤
SELECT t1.id, NULLIF(t1.c, '') AS c FROM pz.t1;

-- name: bench_021 :many
-- expect: NN NN
-- note: GREATEST skips NULL arguments, and t1.b is NOT NULL
SELECT t1.id, GREATEST(t1.a, t1.b) AS g FROM pz.t1;

-- name: bench_022 :many
-- expect: NN
SELECT t1.id FROM pz.t1 WHERE t1.a BETWEEN 1 AND 10 AND t1.ts IS NOT NULL;

-- name: bench_023 :many
-- expect: NN ⊤
SELECT t1.id, t1.c || '-' || t1.d AS s FROM pz.t1;

-- name: bench_024 :many
-- expect: NN
SELECT t1.id FROM pz.t1 WHERE t1.a NOT IN (SELECT t2.a FROM pz.t2);

-- name: bench_025 :many
-- expect: NN ⊤
SELECT t1.id, t2.id AS id2 FROM pz.t1 FULL JOIN pz.t2 ON t1.id = t2.id WHERE t1.id IS NOT NULL;

-- name: bench_026 :many
-- expect: NN ⊤
-- witness: INSERT INTO pz.t1 (id, b, d) VALUES (1, 1, 'd'); INSERT INTO pz.td (id, a) VALUES (1, 1); INSERT INTO pz.t2 (id, b, n) VALUES (1, 1, (SELECT n FROM pz.t2 WHERE false))
-- note: t2.n is of the NOT NULL domain pz.nnint, but the NULL of an empty scalar subquery is stored unchecked (CREATE DOMAIN's documentation, Notes; corrected 2026-12-23, was NN NN)
SELECT t1.id, t2.n FROM pz.t1 JOIN pz.t2 ON t1.id = t2.id JOIN pz.td ON td.id = t1.id WHERE td.a IS NOT NULL;

-- name: bench_027 :many
-- expect: NN ⊤ NN
SELECT v1.id, v1.a, v1.c FROM pz.v1 WHERE v1.c IS NOT NULL;

-- name: bench_028 :many
-- expect: NN
SELECT t1.id FROM pz.t1 WHERE t1.bo IS TRUE OR t1.a IS NULL;

-- name: bench_029 :many
-- expect: NN ⊤
SELECT t1.id, CASE t1.a WHEN 1 THEN 'one' WHEN 2 THEN 'two' END AS w FROM pz.t1;

-- name: bench_030 :many
-- expect: NN
SELECT DISTINCT t1.a FROM pz.t1 WHERE t1.a IS NOT NULL ORDER BY 1;

-- name: bench_031 :many
-- expect: NN ⊤
SELECT t1.id, l.a FROM pz.t1, LATERAL (SELECT t2.a FROM pz.t2 WHERE t2.id = t1.id LIMIT 1) l;

-- name: bench_032 :many
-- expect: NN NN[⊤]
SELECT t1.id, t1.arr FROM pz.t1 WHERE 1 = ANY (t1.arr);

-- name: bench_033 :many
-- expect: NN
SELECT t1.id FROM pz.t1 WHERE t1.c IS DISTINCT FROM t1.d;

-- name: bench_034 :many
-- expect: NN NN
-- note: t1.a = :p1 holds: :p1 is not NULL
SELECT :p1::int AS p, t1.id FROM pz.t1 WHERE t1.a = :p1;
