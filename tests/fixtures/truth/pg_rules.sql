-- the PostgreSQL behaviors the evaluator relies on, with their value on PostgreSQL 18
-- each constant condition P is checked as three queries: SELECT 1 AS c WHERE P,
-- ... WHERE NOT (P) and ... WHERE (P) IS NULL. The query of PostgreSQL's value of P
-- returns its one row (expect NN), the two others none (expect ⊥)

-- name: pg_rule_001_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) = ROW(1,NULL::int);

-- name: pg_rule_001_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = ROW(1,NULL::int));

-- name: pg_rule_001_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) = ROW(1,NULL::int)) IS NULL;

-- name: pg_rule_002_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) = ROW(2,NULL::int);

-- name: pg_rule_002_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = ROW(2,NULL::int));

-- name: pg_rule_002_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) = ROW(2,NULL::int)) IS NULL;

-- name: pg_rule_003_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int) <> ROW(2,NULL::int);

-- name: pg_rule_003_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) <> ROW(2,NULL::int));

-- name: pg_rule_003_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) <> ROW(2,NULL::int)) IS NULL;

-- name: pg_rule_004_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int) < ROW(2,0);

-- name: pg_rule_004_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) < ROW(2,0));

-- name: pg_rule_004_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) < ROW(2,0)) IS NULL;

-- name: pg_rule_005_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) < ROW(1,5);

-- name: pg_rule_005_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) < ROW(1,5));

-- name: pg_rule_005_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) < ROW(1,5)) IS NULL;

-- name: pg_rule_006_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) BETWEEN ROW(1,0) AND ROW(1,9);

-- name: pg_rule_006_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) BETWEEN ROW(1,0) AND ROW(1,9));

-- name: pg_rule_006_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) BETWEEN ROW(1,0) AND ROW(1,9)) IS NULL;

-- name: pg_rule_010_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair = ROW(1,NULL::int)::pz.pair;

-- name: pg_rule_010_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair = ROW(1,NULL::int)::pz.pair);

-- name: pg_rule_010_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair = ROW(1,NULL::int)::pz.pair) IS NULL;

-- name: pg_rule_011_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int) = ROW(1,NULL::int)::pz.pair;

-- name: pg_rule_011_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = ROW(1,NULL::int)::pz.pair);

-- name: pg_rule_011_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) = ROW(1,NULL::int)::pz.pair) IS NULL;

-- name: pg_rule_012_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair < ROW(1,5)::pz.pair;

-- name: pg_rule_012_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair < ROW(1,5)::pz.pair);

-- name: pg_rule_012_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair < ROW(1,5)::pz.pair) IS NULL;

-- name: pg_rule_013_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair BETWEEN ROW(1,0)::pz.pair AND ROW(1,9)::pz.pair;

-- name: pg_rule_013_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair BETWEEN ROW(1,0)::pz.pair AND ROW(1,9)::pz.pair);

-- name: pg_rule_013_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair BETWEEN ROW(1,0)::pz.pair AND ROW(1,9)::pz.pair) IS NULL;

-- name: pg_rule_020_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int, 1) <> (SELECT NULL::int, 2);

-- name: pg_rule_020_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int, 1) <> (SELECT NULL::int, 2));

-- name: pg_rule_020_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, 1) <> (SELECT NULL::int, 2)) IS NULL;

-- name: pg_rule_021_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL::int) = (SELECT 1, 2 WHERE false);

-- name: pg_rule_021_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL::int) = (SELECT 1, 2 WHERE false));

-- name: pg_rule_021_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, NULL::int) = (SELECT 1, 2 WHERE false)) IS NULL;

-- name: pg_rule_022_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int, 1) = (SELECT 2, 2);

-- name: pg_rule_022_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(NULL::int, 1) = (SELECT 2, 2));

-- name: pg_rule_022_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, 1) = (SELECT 2, 2)) IS NULL;

-- name: pg_rule_030_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IN (ROW(1,NULL::int));

-- name: pg_rule_030_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IN (ROW(1,NULL::int)));

-- name: pg_rule_030_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) IN (ROW(1,NULL::int))) IS NULL;

-- name: pg_rule_031_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair);

-- name: pg_rule_031_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair));

-- name: pg_rule_031_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair)) IS NULL;

-- name: pg_rule_032_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::record IN (ROW(1,NULL::int)::record);

-- name: pg_rule_032_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::record IN (ROW(1,NULL::int)::record));

-- name: pg_rule_032_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::record IN (ROW(1,NULL::int)::record)) IS NULL;

-- name: pg_rule_033_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IN (ROW(1,NULL::int), ROW(3,4));

-- name: pg_rule_033_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IN (ROW(1,NULL::int), ROW(3,4)));

-- name: pg_rule_033_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) IN (ROW(1,NULL::int), ROW(3,4))) IS NULL;

-- name: pg_rule_034_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4)::pz.pair);

-- name: pg_rule_034_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4)::pz.pair));

-- name: pg_rule_034_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4)::pz.pair)) IS NULL;

-- name: pg_rule_035_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair IN ('(1,)', '(3,4)');

-- name: pg_rule_035_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair IN ('(1,)', '(3,4)'));

-- name: pg_rule_035_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair IN ('(1,)', '(3,4)')) IS NULL;

-- name: pg_rule_036_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4));

-- name: pg_rule_036_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4)));

-- name: pg_rule_036_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4))) IS NULL;

-- name: pg_rule_037_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::text::pz.pair IN (ROW(1,NULL::int)::pz.pair);

-- name: pg_rule_037_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::text::pz.pair IN (ROW(1,NULL::int)::pz.pair));

-- name: pg_rule_037_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::text::pz.pair IN (ROW(1,NULL::int)::pz.pair)) IS NULL;

-- name: pg_rule_038_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::text IN (ROW(1,NULL::int)::text);

-- name: pg_rule_038_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::text IN (ROW(1,NULL::int)::text));

-- name: pg_rule_038_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::text IN (ROW(1,NULL::int)::text)) IS NULL;

-- name: pg_rule_039_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pairdom IN (ROW(1,NULL::int)::pz.pairdom);

-- name: pg_rule_039_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pairdom IN (ROW(1,NULL::int)::pz.pairdom));

-- name: pg_rule_039_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pairdom IN (ROW(1,NULL::int)::pz.pairdom)) IS NULL;

-- name: pg_rule_040_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td IN (ROW(1,2,3)::pz.td);

-- name: pg_rule_040_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td IN (ROW(1,2,3)::pz.td));

-- name: pg_rule_040_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td IN (ROW(1,2,3)::pz.td)) IS NULL;

-- name: pg_rule_041_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td = ROW(1,2,3)::pz.td;

-- name: pg_rule_041_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td = ROW(1,2,3)::pz.td);

-- name: pg_rule_041_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td = ROW(1,2,3)::pz.td) IS NULL;

-- name: pg_rule_042_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td IS NOT NULL;

-- name: pg_rule_042_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td IS NOT NULL);

-- name: pg_rule_042_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td IS NOT NULL) IS NULL;

-- name: pg_rule_050_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) = ANY (SELECT 1, NULL::int);

-- name: pg_rule_050_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = ANY (SELECT 1, NULL::int));

-- name: pg_rule_050_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) = ANY (SELECT 1, NULL::int)) IS NULL;

-- name: pg_rule_051_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair = ANY (SELECT 1, NULL::int);

-- name: pg_rule_051_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair = ANY (SELECT 1, NULL::int));

-- name: pg_rule_051_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair = ANY (SELECT 1, NULL::int)) IS NULL;

-- name: pg_rule_052_true :many
-- refused: prepare
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair = ANY (SELECT ROW(1,NULL::int)::pz.pair);

-- name: pg_rule_052_false :many
-- refused: prepare
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair = ANY (SELECT ROW(1,NULL::int)::pz.pair));

-- name: pg_rule_052_null :many
-- refused: prepare
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair = ANY (SELECT ROW(1,NULL::int)::pz.pair)) IS NULL;

-- name: pg_rule_053_true :many
-- refused: prepare
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, 3);

-- name: pg_rule_053_false :many
-- refused: prepare
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, 3));

-- name: pg_rule_053_null :many
-- refused: prepare
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, 3)) IS NULL;

-- name: pg_rule_054_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, 5, 3);

-- name: pg_rule_054_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, 5, 3));

-- name: pg_rule_054_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, 5, 3)) IS NULL;

-- name: pg_rule_055_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::text = ANY (SELECT ROW(1,NULL::int)::text);

-- name: pg_rule_055_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::text = ANY (SELECT ROW(1,NULL::int)::text));

-- name: pg_rule_055_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::text = ANY (SELECT ROW(1,NULL::int)::text)) IS NULL;

-- name: pg_rule_056_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pairdom = ANY (SELECT ROW(1,NULL::int)::pz.pairdom);

-- name: pg_rule_056_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pairdom = ANY (SELECT ROW(1,NULL::int)::pz.pairdom));

-- name: pg_rule_056_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pairdom = ANY (SELECT ROW(1,NULL::int)::pz.pairdom)) IS NULL;

-- name: pg_rule_060_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int) = ANY (ARRAY[ROW(1,NULL::int)]);

-- name: pg_rule_060_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = ANY (ARRAY[ROW(1,NULL::int)]));

-- name: pg_rule_060_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) = ANY (ARRAY[ROW(1,NULL::int)])) IS NULL;

-- name: pg_rule_061_true :many
-- expect: NN
SELECT 1 AS c WHERE CASE ROW(1,NULL::int) WHEN ROW(1,NULL::int) THEN true END;

-- name: pg_rule_061_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (CASE ROW(1,NULL::int) WHEN ROW(1,NULL::int) THEN true END);

-- name: pg_rule_061_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (CASE ROW(1,NULL::int) WHEN ROW(1,NULL::int) THEN true END) IS NULL;

-- name: pg_rule_062_true :many
-- expect: NN
SELECT 1 AS c WHERE NULLIF(ROW(1,NULL::int), ROW(1,NULL::int)) IS NULL;

-- name: pg_rule_062_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULLIF(ROW(1,NULL::int), ROW(1,NULL::int)) IS NULL);

-- name: pg_rule_062_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULLIF(ROW(1,NULL::int), ROW(1,NULL::int)) IS NULL) IS NULL;

-- name: pg_rule_063_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int) IS NOT DISTINCT FROM ROW(1,NULL::int);

-- name: pg_rule_063_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IS NOT DISTINCT FROM ROW(1,NULL::int));

-- name: pg_rule_063_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) IS NOT DISTINCT FROM ROW(1,NULL::int)) IS NULL;

-- name: pg_rule_064_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int,NULL::int)::pz.pair IS NOT DISTINCT FROM NULL;

-- name: pg_rule_064_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(NULL::int,NULL::int)::pz.pair IS NOT DISTINCT FROM NULL);

-- name: pg_rule_064_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int)::pz.pair IS NOT DISTINCT FROM NULL) IS NULL;

-- name: pg_rule_070_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IS NULL;

-- name: pg_rule_070_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IS NULL);

-- name: pg_rule_070_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) IS NULL) IS NULL;

-- name: pg_rule_071_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IS NOT NULL;

-- name: pg_rule_071_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IS NOT NULL);

-- name: pg_rule_071_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) IS NOT NULL) IS NULL;

-- name: pg_rule_072_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int,NULL::int)::pz.pair IS NULL;

-- name: pg_rule_072_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int,NULL::int)::pz.pair IS NULL);

-- name: pg_rule_072_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int)::pz.pair IS NULL) IS NULL;

-- name: pg_rule_073_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int,NULL::int)::text IS NULL;

-- name: pg_rule_073_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(NULL::int,NULL::int)::text IS NULL);

-- name: pg_rule_073_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int)::text IS NULL) IS NULL;

-- name: pg_rule_074_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int,NULL::int)::pz.pairdom IS NULL;

-- name: pg_rule_074_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int,NULL::int)::pz.pairdom IS NULL);

-- name: pg_rule_074_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int)::pz.pairdom IS NULL) IS NULL;

-- name: pg_rule_075_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int,NULL::int)::record IS NULL;

-- name: pg_rule_075_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int,NULL::int)::record IS NULL);

-- name: pg_rule_075_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int)::record IS NULL) IS NULL;

-- name: pg_rule_076_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(ROW(NULL::int)) IS NULL;

-- name: pg_rule_076_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(ROW(NULL::int)) IS NULL);

-- name: pg_rule_076_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(ROW(NULL::int)) IS NULL) IS NULL;

-- name: pg_rule_080_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair).b IS NULL;

-- name: pg_rule_080_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1,NULL::int)::pz.pair).b IS NULL);

-- name: pg_rule_080_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1,NULL::int)::pz.pair).b IS NULL) IS NULL;

-- name: pg_rule_081_value :many
-- expect: NN
-- note: not a boolean: the expression's value (1), never NULL
SELECT (ROW(1,2)).f1 AS c;

-- name: pg_rule_082_value :many
-- expect: NN
-- note: not a boolean: the expression's value (1), never NULL
SELECT (ROW(1,2)::record).f1 AS c;

-- name: pg_rule_083_value :many
-- expect: NN
-- note: not a boolean: the expression's value (1), never NULL
SELECT (ROW(1,2)::pz.pair::record).a AS c;

-- name: pg_rule_084_true :many
-- refused: prepare
SELECT 1 AS c WHERE (ROW(1,2)::pz.pair::record).f1;

-- name: pg_rule_084_false :many
-- refused: prepare
SELECT 1 AS c WHERE NOT ((ROW(1,2)::pz.pair::record).f1);

-- name: pg_rule_084_null :many
-- refused: prepare
SELECT 1 AS c WHERE ((ROW(1,2)::pz.pair::record).f1) IS NULL;

-- name: pg_rule_090_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 = ANY (NULL::int[]);

-- name: pg_rule_090_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ANY (NULL::int[]));

-- name: pg_rule_090_null :many
-- expect: NN
SELECT 1 AS c WHERE (1 = ANY (NULL::int[])) IS NULL;

-- name: pg_rule_091_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 = ANY ('{}'::int[]);

-- name: pg_rule_091_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (1 = ANY ('{}'::int[]));

-- name: pg_rule_091_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1 = ANY ('{}'::int[])) IS NULL;

-- name: pg_rule_092_true :many
-- expect: NN
SELECT 1 AS c WHERE 1 = ALL ('{}'::int[]);

-- name: pg_rule_092_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ALL ('{}'::int[]));

-- name: pg_rule_092_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1 = ALL ('{}'::int[])) IS NULL;
