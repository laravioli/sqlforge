-- one query per edge case of the evaluator

-- name: probe_000 :many
-- expect: ⊤
SELECT t1.a = ANY(t1.arr) AS c FROM pz.t1 WHERE t1.arr IS NOT NULL;

-- name: probe_001 :many
-- expect: ⊤
SELECT t1.b = ANY(t1.arr) AS c FROM pz.t1 WHERE t1.arr IS NOT NULL;

-- name: probe_002 :many
-- expect: ⊤
SELECT t1.b <> ALL(t1.arr) AS c FROM pz.t1 WHERE t1.arr IS NOT NULL;

-- name: probe_003 :many
-- expect: ⊤
SELECT t1.b = ANY(t1.arr) AS c FROM pz.t1;

-- name: probe_004 :many
-- expect: ⊤
SELECT t1.a FROM pz.t1 WHERE NOT (t1.a = ANY(t1.arr));

-- name: probe_005 :many
-- expect: ⊤
SELECT t1.arr FROM pz.t1 WHERE (t1.b = ANY(t1.arr)) IS NULL;

-- name: probe_006 :many
-- expect: NN
SELECT t1.arr FROM pz.t1 WHERE (t1.b = ANY(t1.arr)) IS NOT NULL;

-- name: probe_007 :many
-- expect: ⊤
SELECT CASE WHEN t1.b = ANY(t1.arr) THEN 1 WHEN NOT (t1.b = ANY(t1.arr)) THEN 2 END AS c FROM pz.t1 WHERE t1.arr IS NOT NULL;

-- name: probe_008 :many
-- expect: ⊤
SELECT t1.b = ANY(ARRAY[t1.a, 1]) AS c FROM pz.t1;

-- name: probe_009 :many
-- expect: NN
SELECT t1.b = ANY(ARRAY[t1.b, 1]) AS c FROM pz.t1;

-- name: probe_010 :many
-- expect: NN
SELECT t1.b = ANY(ARRAY(SELECT t2.b FROM pz.t2)) AS c FROM pz.t1;

-- name: probe_011 :many
-- expect: ⊤
SELECT t1.b = ANY(ARRAY(SELECT t2.a FROM pz.t2)) AS c FROM pz.t1;

-- name: probe_012 :many
-- expect: ⊤
SELECT t1.b <> ALL(ARRAY[(SELECT t2.a FROM pz.t2 WHERE t2.id = t1.id)]) AS c FROM pz.t1;

-- name: probe_013 :many
-- expect: ⊤
SELECT t1.b = ANY(t1.arr::int[]) AS c FROM pz.t1 WHERE t1.arr IS NOT NULL;

-- name: probe_014 :many
-- expect: NN
SELECT t1.c FROM pz.t1 WHERE t1.c LIKE '%';

-- name: probe_015 :many
-- expect: NN
SELECT t1.c FROM pz.t1 WHERE NOT (t1.c LIKE 'a%');

-- name: probe_016 :many
-- expect: ⊤
SELECT t1.c LIKE 'a%' AS l FROM pz.t1;

-- name: probe_017 :many
-- expect: NN
SELECT t1.d LIKE 'a%' AS l FROM pz.t1;

-- name: probe_018 :many
-- expect: ⊤
SELECT t1.d LIKE t1.c AS l FROM pz.t1;

-- name: probe_019 :many
-- expect: NN
SELECT t1.arr FROM pz.t1 WHERE t1.arr @> ARRAY[1];

-- name: probe_020 :many
-- expect: NN
SELECT t1.arr @> ARRAY[t1.a] AS c FROM pz.t1 WHERE t1.arr IS NOT NULL;

-- name: probe_021 :many
-- expect: ⊤
SELECT t1.arr && t1.arr AS c FROM pz.t1;

-- name: probe_022 :many
-- expect: NN
SELECT t1.c ~ '^a' AS c FROM pz.t1 WHERE t1.c IS NOT NULL;

-- name: probe_023 :many
-- expect: NN
SELECT t1.c FROM pz.t1 WHERE t1.c LIKE ANY (ARRAY['a%', NULL]);

-- name: probe_024 :many
-- expect: ⊤
SELECT t1.c LIKE ANY (ARRAY['a%', NULL]) AS c FROM pz.t1 WHERE t1.c IS NOT NULL;

-- name: probe_025 :many
-- expect: NN
SELECT t1.c FROM pz.t1 WHERE t1.c NOT LIKE ALL (ARRAY['a%', 'b%']);

-- name: probe_026 :many
-- expect: NN
SELECT ARRAY[t1.a, NULL] AS c FROM pz.t1;

-- name: probe_027 :many
-- expect: NN
SELECT ARRAY(SELECT t2.a FROM pz.t2 WHERE false) AS c FROM pz.t1;

-- name: probe_028 :many
-- expect: NN NN NN NN NN
SELECT now() AS a, CURRENT_TIMESTAMP AS b, LOCALTIME AS c, CURRENT_TIME AS d, LOCALTIMESTAMP AS e FROM pz.t1;

-- name: probe_029 :many
-- expect: NN
SELECT COALESCE(t1.arr, ARRAY[]::int[]) AS c FROM pz.t1;

-- name: probe_030 :many
-- expect: ⊥
SELECT t1.id FROM pz.t1 WHERE ARRAY[t1.a] IS NULL;

-- name: probe_031 :many
-- expect: ⊤
SELECT (ROW(t1.a, t1.b)).f1 AS c FROM pz.t1;

-- name: probe_032 :many
-- expect: NN
-- note: a field of an uncast ROW(...) (f1, f2...) is not followed
SELECT (ROW(t1.b, t1.a)).f1 AS c FROM pz.t1;

-- name: probe_033 :many
-- expect: ⊤
SELECT ROW(t1.a, t1.b) = (SELECT t2.a, t2.b FROM pz.t2 WHERE t2.id = t1.id) AS c FROM pz.t1;

-- name: probe_034 :many
-- expect: NN
-- witness: INSERT INTO pz.t1 (id, a, b, d) VALUES (1, 1, 1, 'd'); INSERT INTO pz.t2 (id, a, b, n) VALUES (1, 1, 1, 1)
SELECT t1.id FROM pz.t1 WHERE ROW(t1.a, t1.b) = (SELECT t2.a, t2.b FROM pz.t2 WHERE t2.id = t1.id);

-- name: probe_035 :many
-- expect: NN
SELECT t1.id FROM pz.t1 WHERE ROW(t1.b, 1) <> (SELECT t2.b, NULL::int FROM pz.t2 WHERE t2.id = t1.id);

-- name: probe_036 :many
-- expect: NUL
-- note: a row compared with an empty subquery is NULL: not modeled
SELECT ROW(t1.b, 1) = (SELECT t2.b, 1 FROM pz.t2 WHERE false) AS c FROM pz.t1;

-- name: probe_037 :many
-- expect: ⊤
SELECT ROW(t1.b, 1) = (SELECT t2.b, 1 FROM pz.t2 WHERE t2.id = t1.id) AS c FROM pz.t1;

-- name: probe_038 :many
-- expect: NN NN
SELECT t1.a, ROW(t1.b, 1) AS r FROM pz.t1 WHERE t1.a IS NOT NULL;

-- name: probe_039 :many
-- expect: NN ⊤
SELECT t1.a, t1.b = ALL(t1.arr) AS x FROM pz.t1 WHERE t1.a IS NOT NULL;

-- name: probe_040 :many
-- expect: NN ⊤
SELECT t1.a, t1.b = SOME(t1.arr) AS x FROM pz.t1 WHERE t1.a IS NOT NULL;

-- name: probe_041 :many
-- expect: NN
SELECT ROW(count(*), 1) AS r FROM pz.t1 WHERE false;

-- name: probe_042 :many
-- expect: NN
SELECT count(*) > ALL(ARRAY[1]) AS r FROM pz.t1 WHERE false;

-- name: probe_043 :many
-- expect: ⊥
SELECT ROW(t1.a) AS r FROM pz.t1 WHERE false;

-- name: probe_044 :many
-- expect: NN
SELECT ROW(max(t1.a), 1) AS r FROM pz.t1 WHERE t1.a IS NOT NULL;

-- name: probe_045 :many
-- expect: NN NN
SELECT ROW(t1.a, 1) AS r, max(t1.b) AS m FROM pz.t1 GROUP BY t1.a;

-- name: probe_046 :many
-- expect: ⊤
SELECT (SELECT ROW(t2.a, 1) FROM pz.t2 WHERE t2.id = t1.id) AS r FROM pz.t1;

-- name: probe_047 :many
-- expect: NN
SELECT t1.a::text AS c FROM pz.t1 WHERE t1.a::text LIKE '1%';

-- name: probe_048 :many
-- expect: NN
SELECT t1.p::text AS c FROM pz.t1 WHERE t1.p IS NOT NULL;

-- name: probe_049 :many
-- expect: NUL
SELECT t1.p FROM pz.t1 WHERE t1.p::text IS NULL;

-- name: probe_050 :many
-- expect: NN
SELECT (t1.p::pz.pair).a AS c FROM pz.t1 WHERE t1.p IS NOT NULL;

-- name: probe_051 :many
-- expect: NN
SELECT t1.p = t1.q AS c FROM pz.t1 WHERE t1.p IS NOT NULL AND t1.q IS NOT NULL;

-- name: probe_052 :many
-- expect: NN
SELECT ROW(t1.a, t1.b)::pz.pair IS NULL AS c FROM pz.t1;

-- name: probe_053 :many
-- expect: NUL
SELECT t1.a FROM pz.t1 WHERE ROW(t1.a, t1.a)::pz.pair IS NULL;

-- name: probe_054 :many
-- expect: NN
SELECT t1.a FROM pz.t1 WHERE ROW(t1.a, t1.b)::pz.pair IS NOT NULL;

-- name: probe_055 :many
-- expect: NN
SELECT t1.a FROM pz.t1 WHERE ROW(t1.a, t1.b)::pz.pair = ROW(1, 2)::pz.pair;

-- name: probe_056 :many
-- expect: NN
-- note: ROW(...)::pair IN (subquery) true sets each field: not modeled
SELECT t1.a FROM pz.t1 WHERE ROW(t1.a, t1.b)::pz.pair IN (SELECT t2.a, t2.b FROM pz.t2);

-- name: probe_057 :many
-- expect: ⊤
-- witness: INSERT INTO pz.t1 (id, a, b, d, p) VALUES (1, NULL, 2, 'd', ROW(1, 2))
SELECT t1.a FROM pz.t1 WHERE t1.p IN (ROW(t1.a, t1.b)::pz.pair, ROW(1, 2)::pz.pair);

-- name: probe_058 :many
-- expect: NN
SELECT (ROW(t1.a, t1.b)::pz.pair).b AS c FROM pz.t1;

-- name: probe_059 :many
-- expect: NN
SELECT ROW(t1.a, t1.b)::pz.pair::text AS c FROM pz.t1;

-- name: probe_060 :many
-- expect: NN
SELECT t1.q::text AS c FROM pz.t1 WHERE (t1.q).a IS NOT NULL;

-- name: probe_061 :many
-- expect: NN
SELECT t2.m::text AS c FROM pz.t2 WHERE t2.m > 'sad'::pz.mood;

-- name: probe_062 :many
-- expect: ⊤
-- witness: INSERT INTO pz.t1 (id, b, d, ts) VALUES (1, 1, 'd', now())
SELECT t1.ts::date AS d FROM pz.t1 WHERE t1.ts::date = CURRENT_DATE OR t1.ts IS NULL;

-- name: probe_063 :many
-- expect: ⊥
SELECT t1.c::int AS c FROM pz.t1 WHERE false;

-- name: probe_064 :many
-- expect: NN
SELECT CAST(t1.a AS bigint) + 1 AS c FROM pz.t1 WHERE t1.a > 0;

-- name: probe_065 :many
-- expect: NN
SELECT d.v FROM (SELECT t1.a::bigint AS v FROM pz.t1) d WHERE d.v IS NOT NULL;

-- name: probe_066 :many
-- expect: NUL
SELECT d.v FROM (SELECT t1.a::bigint AS v FROM pz.t1) d WHERE d.v IS NULL;

-- name: probe_067 :many
-- expect: NN
SELECT t1.id FROM pz.t1 WHERE t1.a::int = t1.a::int;

-- name: probe_068 :many
-- expect: NN
SELECT t1.a FROM pz.t1 WHERE t1.a::int = t1.a::int;

-- name: probe_069 :many
-- expect: NN
SELECT CASE WHEN t1.a::numeric > 0 THEN 1 WHEN t1.a::numeric <= 0 THEN 2 END AS c FROM pz.t1 WHERE t1.a IS NOT NULL;

-- name: probe_070 :many
-- expect: NN
-- note: the engine compares no values (a > 0 or a <= 0 holds for any a)
SELECT CASE WHEN t1.a::numeric > 0 THEN 1 WHEN t1.a <= 0 THEN 2 END AS c FROM pz.t1 WHERE t1.a IS NOT NULL;
