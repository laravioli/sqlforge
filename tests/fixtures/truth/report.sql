-- row IN lists with coerced fields
-- each constant condition P is checked as three queries: SELECT 1 AS c WHERE P,
-- ... WHERE NOT (P) and ... WHERE (P) IS NULL. The query of PostgreSQL's value of P
-- returns its one row (expect NN), the two others none (expect ⊥)

-- name: cases_report_000_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1.4, 2)::pz.pair = ROW(1, 2)::pz.pair AND NOT (1.4 = 1);

-- name: cases_report_000_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1.4, 2)::pz.pair = ROW(1, 2)::pz.pair AND NOT (1.4 = 1));

-- name: cases_report_000_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1.4, 2)::pz.pair = ROW(1, 2)::pz.pair AND NOT (1.4 = 1)) IS NULL;

-- name: cases_report_001_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1.6, 2)::pz.pair IS NOT DISTINCT FROM ROW(2, 2)::pz.pair AND 1.6 <> 2;

-- name: cases_report_001_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1.6, 2)::pz.pair IS NOT DISTINCT FROM ROW(2, 2)::pz.pair AND 1.6 <> 2);

-- name: cases_report_001_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1.6, 2)::pz.pair IS NOT DISTINCT FROM ROW(2, 2)::pz.pair AND 1.6 <> 2) IS NULL;

-- name: cases_report_002_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, 2) IN (ROW(1.4, 2)::pz.pair) AND NOT (1 = 1.4);

-- name: cases_report_002_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, 2) IN (ROW(1.4, 2)::pz.pair) AND NOT (1 = 1.4));

-- name: cases_report_002_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, 2) IN (ROW(1.4, 2)::pz.pair) AND NOT (1 = 1.4)) IS NULL;

-- name: cases_report_003_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int, 1.4) IN (('01', 1.4)::pz.pair);

-- name: cases_report_003_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(NULL::int, 1.4) IN (('01', 1.4)::pz.pair));

-- name: cases_report_003_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, 1.4) IN (('01', 1.4)::pz.pair)) IS NULL;

-- name: cases_report_004_true :many
-- expect: NN
SELECT 1 AS c WHERE CASE (2.4, '01')::pz.pair WHEN ROW(2, 1)::pz.pair THEN true ELSE false END AND NOT (2 IS NOT DISTINCT FROM 2.4);

-- name: cases_report_004_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (CASE (2.4, '01')::pz.pair WHEN ROW(2, 1)::pz.pair THEN true ELSE false END AND NOT (2 IS NOT DISTINCT FROM 2.4));

-- name: cases_report_004_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (CASE (2.4, '01')::pz.pair WHEN ROW(2, 1)::pz.pair THEN true ELSE false END AND NOT (2 IS NOT DISTINCT FROM 2.4)) IS NULL;

-- name: cases_report_005_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, NULL::int)::pz.pair IN (ROW(1, NULL::int)::pz.pair, ROW(3, 4)::pz.pair);

-- name: cases_report_005_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL::int)::pz.pair IN (ROW(1, NULL::int)::pz.pair, ROW(3, 4)::pz.pair));

-- name: cases_report_005_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL::int)::pz.pair IN (ROW(1, NULL::int)::pz.pair, ROW(3, 4)::pz.pair)) IS NULL;

-- name: cases_report_006_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, NULL::int)::text IN (ROW(1, NULL::int)::text);

-- name: cases_report_006_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL::int)::text IN (ROW(1, NULL::int)::text));

-- name: cases_report_006_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL::int)::text IN (ROW(1, NULL::int)::text)) IS NULL;

-- name: cases_report_007_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, NULL::int)::pz.pairdom IN (ROW(1, NULL::int)::pz.pairdom);

-- name: cases_report_007_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL::int)::pz.pairdom IN (ROW(1, NULL::int)::pz.pairdom));

-- name: cases_report_007_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL::int)::pz.pairdom IN (ROW(1, NULL::int)::pz.pairdom)) IS NULL;

-- name: cases_report_008_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, 2, 3)::pz.td IN (ROW(1, 2, 3)::pz.td);

-- name: cases_report_008_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, 2, 3)::pz.td IN (ROW(1, 2, 3)::pz.td));

-- name: cases_report_008_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, 2, 3)::pz.td IN (ROW(1, 2, 3)::pz.td)) IS NULL;

-- name: cases_report_009_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, 2, 3)::pz.td IN (SELECT 1, 2, 5, 3);

-- name: cases_report_009_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, 2, 3)::pz.td IN (SELECT 1, 2, 5, 3));

-- name: cases_report_009_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, 2, 3)::pz.td IN (SELECT 1, 2, 5, 3)) IS NULL;

-- name: cases_report_010_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int, 1) <> (SELECT NULL::int, 2);

-- name: cases_report_010_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int, 1) <> (SELECT NULL::int, 2));

-- name: cases_report_010_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, 1) <> (SELECT NULL::int, 2)) IS NULL;

-- name: cases_report_011_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, 2)).f1 IS NULL;

-- name: cases_report_011_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((ROW(1, 2)).f1 IS NULL);

-- name: cases_report_011_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1, 2)).f1 IS NULL) IS NULL;

-- name: cases_report_012_true :many
-- expect: NN
SELECT 1 AS c WHERE '01' IN ('1', 2) AND NOT ('01' = '1') AND NOT ('01' = 2);

-- name: cases_report_012_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('01' IN ('1', 2) AND NOT ('01' = '1') AND NOT ('01' = 2));

-- name: cases_report_012_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('01' IN ('1', 2) AND NOT ('01' = '1') AND NOT ('01' = 2)) IS NULL;

-- name: cases_report_013_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL) = ROW(1, NULL);

-- name: cases_report_013_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL) = ROW(1, NULL));

-- name: cases_report_013_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, NULL) = ROW(1, NULL)) IS NULL;

-- name: cases_report_014_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair = ROW(1, NULL)::pz.pair;

-- name: cases_report_014_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair = ROW(1, NULL)::pz.pair);

-- name: cases_report_014_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair = ROW(1, NULL)::pz.pair) IS NULL;

-- name: cases_report_015_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (1, 2) < (1, NULL);

-- name: cases_report_015_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((1, 2) < (1, NULL));

-- name: cases_report_015_null :many
-- expect: NN
SELECT 1 AS c WHERE ((1, 2) < (1, NULL)) IS NULL;

-- name: cases_report_016_true :many
-- expect: NN
SELECT 1 AS c WHERE (1, 2) < (2, NULL);

-- name: cases_report_016_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((1, 2) < (2, NULL));

-- name: cases_report_016_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((1, 2) < (2, NULL)) IS NULL;

-- name: cases_report_017_true :many
-- expect: ⊥
SELECT 1 AS c WHERE NULL::int = ANY('{}'::int[]);

-- name: cases_report_017_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (NULL::int = ANY('{}'::int[]));

-- name: cases_report_017_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::int = ANY('{}'::int[])) IS NULL;

-- name: cases_report_018_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::int NOT IN (SELECT 1 WHERE false);

-- name: cases_report_018_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::int NOT IN (SELECT 1 WHERE false));

-- name: cases_report_018_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::int NOT IN (SELECT 1 WHERE false)) IS NULL;

-- name: cases_report_019_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 3 NOT IN (1, NULL);

-- name: cases_report_019_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (3 NOT IN (1, NULL));

-- name: cases_report_019_null :many
-- expect: NN
SELECT 1 AS c WHERE (3 NOT IN (1, NULL)) IS NULL;

-- name: cases_report_020_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 5 BETWEEN NULL AND 2;

-- name: cases_report_020_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (5 BETWEEN NULL AND 2);

-- name: cases_report_020_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (5 BETWEEN NULL AND 2) IS NULL;

-- name: cases_report_021_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL) IS NULL;

-- name: cases_report_021_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1, NULL) IS NULL);

-- name: cases_report_021_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL) IS NULL) IS NULL;

-- name: cases_report_022_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL, NULL) IS NULL;

-- name: cases_report_022_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL, NULL) IS NULL);

-- name: cases_report_022_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL, NULL) IS NULL) IS NULL;

-- name: cases_report_023_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL) IS NOT NULL;

-- name: cases_report_023_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1, NULL) IS NOT NULL);

-- name: cases_report_023_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL) IS NOT NULL) IS NULL;

-- name: cases_report_024_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(ROW(NULL, NULL), NULL) IS NULL;

-- name: cases_report_024_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(ROW(NULL, NULL), NULL) IS NULL);

-- name: cases_report_024_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(ROW(NULL, NULL), NULL) IS NULL) IS NULL;

-- name: cases_report_025_true :many
-- expect: NN
SELECT 1 AS c WHERE EXISTS (SELECT count(*) WHERE false);

-- name: cases_report_025_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (EXISTS (SELECT count(*) WHERE false));

-- name: cases_report_025_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (EXISTS (SELECT count(*) WHERE false)) IS NULL;
