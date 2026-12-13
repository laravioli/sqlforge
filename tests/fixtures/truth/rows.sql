-- row comparisons, casts and composites with typed NULLs
-- dropped (PostgreSQL rejects them): cases_rows_094: cannot cast type integer to pair; cases_rows_095: cannot cast type integer to pair; cases_rows_096: cannot cast type integer to pair; cases_rows_097: cannot cast type integer to pair; cases_rows_113: unequal number of entries in row expressions
-- each constant condition P is checked as three queries: SELECT 1 AS c WHERE P,
-- ... WHERE NOT (P) and ... WHERE (P) IS NULL. The query of PostgreSQL's value of P
-- returns its one row (expect NN), the two others none (expect ⊥)

-- name: cases_rows_000_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) = ROW(1,NULL::int);

-- name: cases_rows_000_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = ROW(1,NULL::int));

-- name: cases_rows_000_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) = ROW(1,NULL::int)) IS NULL;

-- name: cases_rows_001_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) = ROW(2,NULL::int);

-- name: cases_rows_001_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = ROW(2,NULL::int));

-- name: cases_rows_001_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) = ROW(2,NULL::int)) IS NULL;

-- name: cases_rows_002_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int) <> ROW(2,NULL::int);

-- name: cases_rows_002_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) <> ROW(2,NULL::int));

-- name: cases_rows_002_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) <> ROW(2,NULL::int)) IS NULL;

-- name: cases_rows_003_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) <> ROW(1,NULL::int);

-- name: cases_rows_003_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) <> ROW(1,NULL::int));

-- name: cases_rows_003_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) <> ROW(1,NULL::int)) IS NULL;

-- name: cases_rows_004_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair = ROW(1,NULL::int)::pz.pair;

-- name: cases_rows_004_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair = ROW(1,NULL::int)::pz.pair);

-- name: cases_rows_004_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair = ROW(1,NULL::int)::pz.pair) IS NULL;

-- name: cases_rows_005_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int) = ROW(1,NULL::int)::pz.pair;

-- name: cases_rows_005_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = ROW(1,NULL::int)::pz.pair);

-- name: cases_rows_005_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) = ROW(1,NULL::int)::pz.pair) IS NULL;

-- name: cases_rows_006_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair = ROW(1,NULL::int);

-- name: cases_rows_006_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair = ROW(1,NULL::int));

-- name: cases_rows_006_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair = ROW(1,NULL::int)) IS NULL;

-- name: cases_rows_007_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int) < ROW(2,0);

-- name: cases_rows_007_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) < ROW(2,0));

-- name: cases_rows_007_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) < ROW(2,0)) IS NULL;

-- name: cases_rows_008_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) < ROW(1,5);

-- name: cases_rows_008_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) < ROW(1,5));

-- name: cases_rows_008_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) < ROW(1,5)) IS NULL;

-- name: cases_rows_009_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2) <= ROW(1,2);

-- name: cases_rows_009_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2) <= ROW(1,2));

-- name: cases_rows_009_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2) <= ROW(1,2)) IS NULL;

-- name: cases_rows_010_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,2) < ROW(1,2);

-- name: cases_rows_010_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,2) < ROW(1,2));

-- name: cases_rows_010_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2) < ROW(1,2)) IS NULL;

-- name: cases_rows_011_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int,1) > ROW(1,1);

-- name: cases_rows_011_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int,1) > ROW(1,1));

-- name: cases_rows_011_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(NULL::int,1) > ROW(1,1)) IS NULL;

-- name: cases_rows_012_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair < ROW(1,5)::pz.pair;

-- name: cases_rows_012_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair < ROW(1,5)::pz.pair);

-- name: cases_rows_012_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair < ROW(1,5)::pz.pair) IS NULL;

-- name: cases_rows_013_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) BETWEEN ROW(1,0) AND ROW(1,9);

-- name: cases_rows_013_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) BETWEEN ROW(1,0) AND ROW(1,9));

-- name: cases_rows_013_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) BETWEEN ROW(1,0) AND ROW(1,9)) IS NULL;

-- name: cases_rows_014_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair BETWEEN ROW(1,0)::pz.pair AND ROW(1,9)::pz.pair;

-- name: cases_rows_014_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair BETWEEN ROW(1,0)::pz.pair AND ROW(1,9)::pz.pair);

-- name: cases_rows_014_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair BETWEEN ROW(1,0)::pz.pair AND ROW(1,9)::pz.pair) IS NULL;

-- name: cases_rows_015_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) BETWEEN SYMMETRIC ROW(1,9) AND ROW(1,0);

-- name: cases_rows_015_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) BETWEEN SYMMETRIC ROW(1,9) AND ROW(1,0));

-- name: cases_rows_015_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) BETWEEN SYMMETRIC ROW(1,9) AND ROW(1,0)) IS NULL;

-- name: cases_rows_016_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int) IS NOT DISTINCT FROM ROW(1,NULL::int);

-- name: cases_rows_016_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IS NOT DISTINCT FROM ROW(1,NULL::int));

-- name: cases_rows_016_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) IS NOT DISTINCT FROM ROW(1,NULL::int)) IS NULL;

-- name: cases_rows_017_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IS DISTINCT FROM ROW(1,NULL::int)::pz.pair;

-- name: cases_rows_017_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IS DISTINCT FROM ROW(1,NULL::int)::pz.pair);

-- name: cases_rows_017_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) IS DISTINCT FROM ROW(1,NULL::int)::pz.pair) IS NULL;

-- name: cases_rows_018_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IN (ROW(1,NULL::int));

-- name: cases_rows_018_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IN (ROW(1,NULL::int)));

-- name: cases_rows_018_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) IN (ROW(1,NULL::int))) IS NULL;

-- name: cases_rows_019_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair);

-- name: cases_rows_019_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair));

-- name: cases_rows_019_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair)) IS NULL;

-- name: cases_rows_020_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4)::pz.pair);

-- name: cases_rows_020_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4)::pz.pair));

-- name: cases_rows_020_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4)::pz.pair)) IS NULL;

-- name: cases_rows_021_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IN (ROW(1,NULL::int), ROW(3,4));

-- name: cases_rows_021_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IN (ROW(1,NULL::int), ROW(3,4)));

-- name: cases_rows_021_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) IN (ROW(1,NULL::int), ROW(3,4))) IS NULL;

-- name: cases_rows_022_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4));

-- name: cases_rows_022_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4)));

-- name: cases_rows_022_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)::pz.pair, ROW(3,4))) IS NULL;

-- name: cases_rows_023_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::text IN (ROW(1,NULL::int)::text);

-- name: cases_rows_023_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::text IN (ROW(1,NULL::int)::text));

-- name: cases_rows_023_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::text IN (ROW(1,NULL::int)::text)) IS NULL;

-- name: cases_rows_024_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::text IN (ROW(1,NULL::int)::text, 'x');

-- name: cases_rows_024_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::text IN (ROW(1,NULL::int)::text, 'x'));

-- name: cases_rows_024_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::text IN (ROW(1,NULL::int)::text, 'x')) IS NULL;

-- name: cases_rows_025_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::record IN (ROW(1,NULL::int)::record);

-- name: cases_rows_025_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::record IN (ROW(1,NULL::int)::record));

-- name: cases_rows_025_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::record IN (ROW(1,NULL::int)::record)) IS NULL;

-- name: cases_rows_026_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair::record IN (ROW(1,NULL::int)::pz.pair::record);

-- name: cases_rows_026_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair::record IN (ROW(1,NULL::int)::pz.pair::record));

-- name: cases_rows_026_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair::record IN (ROW(1,NULL::int)::pz.pair::record)) IS NULL;

-- name: cases_rows_027_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair::text IN (ROW(1,NULL::int)::pz.pair::text);

-- name: cases_rows_027_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair::text IN (ROW(1,NULL::int)::pz.pair::text));

-- name: cases_rows_027_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair::text IN (ROW(1,NULL::int)::pz.pair::text)) IS NULL;

-- name: cases_rows_028_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::text::pz.pair IN (ROW(1,NULL::int)::text::pz.pair);

-- name: cases_rows_028_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::text::pz.pair IN (ROW(1,NULL::int)::text::pz.pair));

-- name: cases_rows_028_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::text::pz.pair IN (ROW(1,NULL::int)::text::pz.pair)) IS NULL;

-- name: cases_rows_029_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pairdom IN (ROW(1,NULL::int)::pz.pairdom);

-- name: cases_rows_029_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pairdom IN (ROW(1,NULL::int)::pz.pairdom));

-- name: cases_rows_029_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pairdom IN (ROW(1,NULL::int)::pz.pairdom)) IS NULL;

-- name: cases_rows_030_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pairdom = ROW(1,NULL::int)::pz.pairdom;

-- name: cases_rows_030_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pairdom = ROW(1,NULL::int)::pz.pairdom);

-- name: cases_rows_030_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pairdom = ROW(1,NULL::int)::pz.pairdom) IS NULL;

-- name: cases_rows_031_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) NOT IN (ROW(1,NULL::int), ROW(2,NULL::int));

-- name: cases_rows_031_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) NOT IN (ROW(1,NULL::int), ROW(2,NULL::int)));

-- name: cases_rows_031_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) NOT IN (ROW(1,NULL::int), ROW(2,NULL::int))) IS NULL;

-- name: cases_rows_032_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(2,NULL::int) NOT IN (ROW(1,NULL::int), ROW(3,NULL::int));

-- name: cases_rows_032_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(2,NULL::int) NOT IN (ROW(1,NULL::int), ROW(3,NULL::int)));

-- name: cases_rows_032_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(2,NULL::int) NOT IN (ROW(1,NULL::int), ROW(3,NULL::int))) IS NULL;

-- name: cases_rows_033_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) = ANY (SELECT 1, NULL::int);

-- name: cases_rows_033_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = ANY (SELECT 1, NULL::int));

-- name: cases_rows_033_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) = ANY (SELECT 1, NULL::int)) IS NULL;

-- name: cases_rows_034_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair = ANY (SELECT 1, NULL::int);

-- name: cases_rows_034_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair = ANY (SELECT 1, NULL::int));

-- name: cases_rows_034_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair = ANY (SELECT 1, NULL::int)) IS NULL;

-- name: cases_rows_035_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2) = ANY (SELECT 1, 2);

-- name: cases_rows_035_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2) = ANY (SELECT 1, 2));

-- name: cases_rows_035_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2) = ANY (SELECT 1, 2)) IS NULL;

-- name: cases_rows_036_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2) <> ALL (SELECT 1, 2 WHERE false);

-- name: cases_rows_036_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2) <> ALL (SELECT 1, 2 WHERE false));

-- name: cases_rows_036_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2) <> ALL (SELECT 1, 2 WHERE false)) IS NULL;

-- name: cases_rows_037_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IN (SELECT 1, 2);

-- name: cases_rows_037_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IN (SELECT 1, 2));

-- name: cases_rows_037_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) IN (SELECT 1, 2)) IS NULL;

-- name: cases_rows_038_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::text = ANY (SELECT ROW(1,NULL::int)::text);

-- name: cases_rows_038_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::text = ANY (SELECT ROW(1,NULL::int)::text));

-- name: cases_rows_038_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::text = ANY (SELECT ROW(1,NULL::int)::text)) IS NULL;

-- name: cases_rows_039_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int) = ANY (ARRAY[ROW(1,NULL::int)]);

-- name: cases_rows_039_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = ANY (ARRAY[ROW(1,NULL::int)]));

-- name: cases_rows_039_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) = ANY (ARRAY[ROW(1,NULL::int)])) IS NULL;

-- name: cases_rows_040_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair = ANY (ARRAY[ROW(1,NULL::int)::pz.pair]);

-- name: cases_rows_040_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair = ANY (ARRAY[ROW(1,NULL::int)::pz.pair]));

-- name: cases_rows_040_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair = ANY (ARRAY[ROW(1,NULL::int)::pz.pair])) IS NULL;

-- name: cases_rows_041_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 = ANY (NULL::int[]);

-- name: cases_rows_041_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ANY (NULL::int[]));

-- name: cases_rows_041_null :many
-- expect: NN
SELECT 1 AS c WHERE (1 = ANY (NULL::int[])) IS NULL;

-- name: cases_rows_042_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 = ANY ('{}'::int[]);

-- name: cases_rows_042_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (1 = ANY ('{}'::int[]));

-- name: cases_rows_042_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1 = ANY ('{}'::int[])) IS NULL;

-- name: cases_rows_043_true :many
-- expect: NN
SELECT 1 AS c WHERE 1 = ALL ('{}'::int[]);

-- name: cases_rows_043_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ALL ('{}'::int[]));

-- name: cases_rows_043_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1 = ALL ('{}'::int[])) IS NULL;

-- name: cases_rows_044_true :many
-- expect: NN
SELECT 1 AS c WHERE 1 = ANY (ARRAY[1, NULL::int]);

-- name: cases_rows_044_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ANY (ARRAY[1, NULL::int]));

-- name: cases_rows_044_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1 = ANY (ARRAY[1, NULL::int])) IS NULL;

-- name: cases_rows_045_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 2 = ANY (ARRAY[1, NULL::int]);

-- name: cases_rows_045_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (2 = ANY (ARRAY[1, NULL::int]));

-- name: cases_rows_045_null :many
-- expect: NN
SELECT 1 AS c WHERE (2 = ANY (ARRAY[1, NULL::int])) IS NULL;

-- name: cases_rows_046_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 2 <> ALL (ARRAY[1, NULL::int]);

-- name: cases_rows_046_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (2 <> ALL (ARRAY[1, NULL::int]));

-- name: cases_rows_046_null :many
-- expect: NN
SELECT 1 AS c WHERE (2 <> ALL (ARRAY[1, NULL::int])) IS NULL;

-- name: cases_rows_047_true :many
-- expect: NN
SELECT 1 AS c WHERE CASE ROW(1,NULL::int) WHEN ROW(1,NULL::int) THEN true END;

-- name: cases_rows_047_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (CASE ROW(1,NULL::int) WHEN ROW(1,NULL::int) THEN true END);

-- name: cases_rows_047_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (CASE ROW(1,NULL::int) WHEN ROW(1,NULL::int) THEN true END) IS NULL;

-- name: cases_rows_048_true :many
-- expect: NN
SELECT 1 AS c WHERE NULLIF(ROW(1,NULL::int), ROW(1,NULL::int)) IS NULL;

-- name: cases_rows_048_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULLIF(ROW(1,NULL::int), ROW(1,NULL::int)) IS NULL);

-- name: cases_rows_048_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULLIF(ROW(1,NULL::int), ROW(1,NULL::int)) IS NULL) IS NULL;

-- name: cases_rows_049_true :many
-- expect: NN
SELECT 1 AS c WHERE NULLIF(ROW(1,NULL::int)::pz.pair, ROW(1,NULL::int)::pz.pair) IS NULL;

-- name: cases_rows_049_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULLIF(ROW(1,NULL::int)::pz.pair, ROW(1,NULL::int)::pz.pair) IS NULL);

-- name: cases_rows_049_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULLIF(ROW(1,NULL::int)::pz.pair, ROW(1,NULL::int)::pz.pair) IS NULL) IS NULL;

-- name: cases_rows_050_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) = (SELECT 1, NULL::int);

-- name: cases_rows_050_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = (SELECT 1, NULL::int));

-- name: cases_rows_050_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) = (SELECT 1, NULL::int)) IS NULL;

-- name: cases_rows_051_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) = (SELECT 1, 2 WHERE false);

-- name: cases_rows_051_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = (SELECT 1, 2 WHERE false));

-- name: cases_rows_051_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) = (SELECT 1, 2 WHERE false)) IS NULL;

-- name: cases_rows_052_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2) = (SELECT 1, 2);

-- name: cases_rows_052_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2) = (SELECT 1, 2));

-- name: cases_rows_052_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2) = (SELECT 1, 2)) IS NULL;

-- name: cases_rows_053_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int,1) = (SELECT 2, 1);

-- name: cases_rows_053_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int,1) = (SELECT 2, 1));

-- name: cases_rows_053_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(NULL::int,1) = (SELECT 2, 1)) IS NULL;

-- name: cases_rows_054_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int,1) = (SELECT 2, 2);

-- name: cases_rows_054_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(NULL::int,1) = (SELECT 2, 2));

-- name: cases_rows_054_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,1) = (SELECT 2, 2)) IS NULL;

-- name: cases_rows_055_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,2) < (SELECT 1, NULL::int);

-- name: cases_rows_055_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2) < (SELECT 1, NULL::int));

-- name: cases_rows_055_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,2) < (SELECT 1, NULL::int)) IS NULL;

-- name: cases_rows_056_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2) <> (SELECT 1, 3);

-- name: cases_rows_056_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2) <> (SELECT 1, 3));

-- name: cases_rows_056_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2) <> (SELECT 1, 3)) IS NULL;

-- name: cases_rows_057_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,2) BETWEEN (SELECT 1, NULL::int) AND (SELECT 2, 0);

-- name: cases_rows_057_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2) BETWEEN (SELECT 1, NULL::int) AND (SELECT 2, 0));

-- name: cases_rows_057_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,2) BETWEEN (SELECT 1, NULL::int) AND (SELECT 2, 0)) IS NULL;

-- name: cases_rows_058_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int, 1) <> (SELECT NULL::int, 2);

-- name: cases_rows_058_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int, 1) <> (SELECT NULL::int, 2));

-- name: cases_rows_058_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, 1) <> (SELECT NULL::int, 2)) IS NULL;

-- name: cases_rows_059_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, NULL::int) < (SELECT 2, NULL::int);

-- name: cases_rows_059_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL::int) < (SELECT 2, NULL::int));

-- name: cases_rows_059_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL::int) < (SELECT 2, NULL::int)) IS NULL;

-- name: cases_rows_060_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int, 1) <> (SELECT NULL::int, 2 WHERE false);

-- name: cases_rows_060_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int, 1) <> (SELECT NULL::int, 2 WHERE false));

-- name: cases_rows_060_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(NULL::int, 1) <> (SELECT NULL::int, 2 WHERE false)) IS NULL;

-- name: cases_rows_061_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, 2) >= (SELECT NULL::int, 2);

-- name: cases_rows_061_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, 2) >= (SELECT NULL::int, 2));

-- name: cases_rows_061_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, 2) >= (SELECT NULL::int, 2)) IS NULL;

-- name: cases_rows_062_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, 2) = (SELECT 1, 2 UNION ALL SELECT 1, 2 LIMIT 1);

-- name: cases_rows_062_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, 2) = (SELECT 1, 2 UNION ALL SELECT 1, 2 LIMIT 1));

-- name: cases_rows_062_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, 2) = (SELECT 1, 2 UNION ALL SELECT 1, 2 LIMIT 1)) IS NULL;

-- name: cases_rows_063_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair = (SELECT ROW(1,NULL::int)::pz.pair);

-- name: cases_rows_063_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair = (SELECT ROW(1,NULL::int)::pz.pair));

-- name: cases_rows_063_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair = (SELECT ROW(1,NULL::int)::pz.pair)) IS NULL;

-- name: cases_rows_064_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair IS DISTINCT FROM NULL;

-- name: cases_rows_064_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair IS DISTINCT FROM NULL);

-- name: cases_rows_064_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair IS DISTINCT FROM NULL) IS NULL;

-- name: cases_rows_065_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int,NULL::int)::pz.pair IS NOT DISTINCT FROM NULL;

-- name: cases_rows_065_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(NULL::int,NULL::int)::pz.pair IS NOT DISTINCT FROM NULL);

-- name: cases_rows_065_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int)::pz.pair IS NOT DISTINCT FROM NULL) IS NULL;

-- name: cases_rows_066_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IS NULL;

-- name: cases_rows_066_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IS NULL);

-- name: cases_rows_066_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) IS NULL) IS NULL;

-- name: cases_rows_067_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IS NOT NULL;

-- name: cases_rows_067_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IS NOT NULL);

-- name: cases_rows_067_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) IS NOT NULL) IS NULL;

-- name: cases_rows_068_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int,NULL::int) IS NULL;

-- name: cases_rows_068_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int,NULL::int) IS NULL);

-- name: cases_rows_068_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int) IS NULL) IS NULL;

-- name: cases_rows_069_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int,NULL::int)::pz.pair IS NULL;

-- name: cases_rows_069_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int,NULL::int)::pz.pair IS NULL);

-- name: cases_rows_069_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int)::pz.pair IS NULL) IS NULL;

-- name: cases_rows_070_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int,NULL::int)::text IS NULL;

-- name: cases_rows_070_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(NULL::int,NULL::int)::text IS NULL);

-- name: cases_rows_070_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int)::text IS NULL) IS NULL;

-- name: cases_rows_071_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(ROW(NULL::int)) IS NULL;

-- name: cases_rows_071_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(ROW(NULL::int)) IS NULL);

-- name: cases_rows_071_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(ROW(NULL::int)) IS NULL) IS NULL;

-- name: cases_rows_072_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int,NULL::int)::pz.pairdom IS NULL;

-- name: cases_rows_072_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int,NULL::int)::pz.pairdom IS NULL);

-- name: cases_rows_072_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int)::pz.pairdom IS NULL) IS NULL;

-- name: cases_rows_073_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int,NULL::int)::record IS NULL;

-- name: cases_rows_073_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int,NULL::int)::record IS NULL);

-- name: cases_rows_073_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int)::record IS NULL) IS NULL;

-- name: cases_rows_074_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair).b IS NULL;

-- name: cases_rows_074_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1,NULL::int)::pz.pair).b IS NULL);

-- name: cases_rows_074_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1,NULL::int)::pz.pair).b IS NULL) IS NULL;

-- name: cases_rows_075_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair).a IS NULL;

-- name: cases_rows_075_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((ROW(1,NULL::int)::pz.pair).a IS NULL);

-- name: cases_rows_075_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1,NULL::int)::pz.pair).a IS NULL) IS NULL;

-- name: cases_rows_076_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)).f2 IS NULL;

-- name: cases_rows_076_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1,NULL::int)).f2 IS NULL);

-- name: cases_rows_076_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1,NULL::int)).f2 IS NULL) IS NULL;

-- name: cases_rows_077_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair).b IS NOT NULL;

-- name: cases_rows_077_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((ROW(1,NULL::int)::pz.pair).b IS NOT NULL);

-- name: cases_rows_077_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1,NULL::int)::pz.pair).b IS NOT NULL) IS NULL;

-- name: cases_rows_078_true :many
-- expect: ⊥
SELECT 1 AS c WHERE '(1,)'::pz.pair IS NULL;

-- name: cases_rows_078_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ('(1,)'::pz.pair IS NULL);

-- name: cases_rows_078_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('(1,)'::pz.pair IS NULL) IS NULL;

-- name: cases_rows_079_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td IN (ROW(1,2,3)::pz.td);

-- name: cases_rows_079_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td IN (ROW(1,2,3)::pz.td));

-- name: cases_rows_079_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td IN (ROW(1,2,3)::pz.td)) IS NULL;

-- name: cases_rows_080_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, NULL::int, 3);

-- name: cases_rows_080_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, NULL::int, 3));

-- name: cases_rows_080_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, NULL::int, 3)) IS NULL;

-- name: cases_rows_081_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, 5, 3);

-- name: cases_rows_081_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, 5, 3));

-- name: cases_rows_081_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td = ANY (SELECT 1, 2, 5, 3)) IS NULL;

-- name: cases_rows_082_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td <> ALL (SELECT 1, 2, 5, 3);

-- name: cases_rows_082_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td <> ALL (SELECT 1, 2, 5, 3));

-- name: cases_rows_082_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td <> ALL (SELECT 1, 2, 5, 3)) IS NULL;

-- name: cases_rows_083_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td IN (SELECT 1, 2, 5, 3);

-- name: cases_rows_083_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td IN (SELECT 1, 2, 5, 3));

-- name: cases_rows_083_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td IN (SELECT 1, 2, 5, 3)) IS NULL;

-- name: cases_rows_084_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair::record IN (SELECT 1, NULL::int);

-- name: cases_rows_084_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair::record IN (SELECT 1, NULL::int));

-- name: cases_rows_084_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair::record IN (SELECT 1, NULL::int)) IS NULL;

-- name: cases_rows_085_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2)::pz.pair = ANY (SELECT 1, 2);

-- name: cases_rows_085_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2)::pz.pair = ANY (SELECT 1, 2));

-- name: cases_rows_085_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2)::pz.pair = ANY (SELECT 1, 2)) IS NULL;

-- name: cases_rows_086_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2)::pz.pair <> ALL (SELECT 1, 3);

-- name: cases_rows_086_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2)::pz.pair <> ALL (SELECT 1, 3));

-- name: cases_rows_086_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2)::pz.pair <> ALL (SELECT 1, 3)) IS NULL;

-- name: cases_rows_087_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td = ROW(1,2,3)::pz.td;

-- name: cases_rows_087_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td = ROW(1,2,3)::pz.td);

-- name: cases_rows_087_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td = ROW(1,2,3)::pz.td) IS NULL;

-- name: cases_rows_088_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2,3)::pz.td IS NOT NULL;

-- name: cases_rows_088_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2,3)::pz.td IS NOT NULL);

-- name: cases_rows_088_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2,3)::pz.td IS NOT NULL) IS NULL;

-- name: cases_rows_089_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int,3)::pz.td IN (ROW(1,NULL::int,3)::pz.td, ROW(2,2,2)::pz.td);

-- name: cases_rows_089_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int,3)::pz.td IN (ROW(1,NULL::int,3)::pz.td, ROW(2,2,2)::pz.td));

-- name: cases_rows_089_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int,3)::pz.td IN (ROW(1,NULL::int,3)::pz.td, ROW(2,2,2)::pz.td)) IS NULL;

-- name: cases_rows_090_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, ROW(2, NULL::int)) = ROW(1, ROW(2, NULL::int));

-- name: cases_rows_090_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, ROW(2, NULL::int)) = ROW(1, ROW(2, NULL::int)));

-- name: cases_rows_090_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, ROW(2, NULL::int)) = ROW(1, ROW(2, NULL::int))) IS NULL;

-- name: cases_rows_091_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, ROW(2, NULL::int)) IN (ROW(1, ROW(2, NULL::int)));

-- name: cases_rows_091_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, ROW(2, NULL::int)) IN (ROW(1, ROW(2, NULL::int))));

-- name: cases_rows_091_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, ROW(2, NULL::int)) IN (ROW(1, ROW(2, NULL::int)))) IS NULL;

-- name: cases_rows_092_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, ROW(2, NULL::int)::pz.pair) = ROW(1, ROW(2, NULL::int)::pz.pair);

-- name: cases_rows_092_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, ROW(2, NULL::int)::pz.pair) = ROW(1, ROW(2, NULL::int)::pz.pair));

-- name: cases_rows_092_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, ROW(2, NULL::int)::pz.pair) = ROW(1, ROW(2, NULL::int)::pz.pair)) IS NULL;

-- name: cases_rows_093_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(ROW(1,NULL::int)) < ROW(ROW(1,2));

-- name: cases_rows_093_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(ROW(1,NULL::int)) < ROW(ROW(1,2)));

-- name: cases_rows_093_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(ROW(1,NULL::int)) < ROW(ROW(1,2))) IS NULL;

-- name: cases_rows_098_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int::int)::pz.pair = '(1,)'::pz.pair;

-- name: cases_rows_098_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int::int)::pz.pair = '(1,)'::pz.pair);

-- name: cases_rows_098_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int::int)::pz.pair = '(1,)'::pz.pair) IS NULL;

-- name: cases_rows_099_true :many
-- expect: NN
SELECT 1 AS c WHERE '(1,2)'::pz.pair = '(1,2)'::pz.pair;

-- name: cases_rows_099_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('(1,2)'::pz.pair = '(1,2)'::pz.pair);

-- name: cases_rows_099_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('(1,2)'::pz.pair = '(1,2)'::pz.pair) IS NULL;

-- name: cases_rows_100_true :many
-- expect: NN
SELECT 1 AS c WHERE '(1,)'::pz.pair = '(1,)'::pz.pair;

-- name: cases_rows_100_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('(1,)'::pz.pair = '(1,)'::pz.pair);

-- name: cases_rows_100_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('(1,)'::pz.pair = '(1,)'::pz.pair) IS NULL;

-- name: cases_rows_101_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::int::text::int IS NULL;

-- name: cases_rows_101_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::int::text::int IS NULL);

-- name: cases_rows_101_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::int::text::int IS NULL) IS NULL;

-- name: cases_rows_102_true :many
-- expect: ⊥
SELECT 1 AS c WHERE '5'::text::int IS NULL;

-- name: cases_rows_102_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ('5'::text::int IS NULL);

-- name: cases_rows_102_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('5'::text::int IS NULL) IS NULL;

-- name: cases_rows_103_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1::bigint IS NULL;

-- name: cases_rows_103_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (1::bigint IS NULL);

-- name: cases_rows_103_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1::bigint IS NULL) IS NULL;

-- name: cases_rows_104_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::int::bigint IS NULL;

-- name: cases_rows_104_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::int::bigint IS NULL);

-- name: cases_rows_104_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::int::bigint IS NULL) IS NULL;

-- name: cases_rows_105_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1::regclass IS NULL;

-- name: cases_rows_105_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (1::regclass IS NULL);

-- name: cases_rows_105_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1::regclass IS NULL) IS NULL;

-- name: cases_rows_106_true :many
-- expect: ⊥
SELECT 1 AS c WHERE '{1}'::int[] IS NULL;

-- name: cases_rows_106_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ('{1}'::int[] IS NULL);

-- name: cases_rows_106_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('{1}'::int[] IS NULL) IS NULL;

-- name: cases_rows_107_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ARRAY[NULL::int] IS NULL;

-- name: cases_rows_107_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ARRAY[NULL::int] IS NULL);

-- name: cases_rows_107_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ARRAY[NULL::int] IS NULL) IS NULL;

-- name: cases_rows_108_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::int::pz.posint IS NULL;

-- name: cases_rows_108_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::int::pz.posint IS NULL);

-- name: cases_rows_108_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::int::pz.posint IS NULL) IS NULL;

-- name: cases_rows_109_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1::pz.posint IS NULL;

-- name: cases_rows_109_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (1::pz.posint IS NULL);

-- name: cases_rows_109_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1::pz.posint IS NULL) IS NULL;

-- name: cases_rows_110_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int) = ROW(1,NULL::int)::record;

-- name: cases_rows_110_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) = ROW(1,NULL::int)::record);

-- name: cases_rows_110_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int) = ROW(1,NULL::int)::record) IS NULL;

-- name: cases_rows_111_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,2) IN (ROW(1,2)::pz.pair, ROW(3,4)::pz.pair);

-- name: cases_rows_111_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,2) IN (ROW(1,2)::pz.pair, ROW(3,4)::pz.pair));

-- name: cases_rows_111_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2) IN (ROW(1,2)::pz.pair, ROW(3,4)::pz.pair)) IS NULL;

-- name: cases_rows_112_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IN (ROW(1,NULL::int)::pz.pair, ROW(3,4)::pz.pair);

-- name: cases_rows_112_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IN (ROW(1,NULL::int)::pz.pair, ROW(3,4)::pz.pair));

-- name: cases_rows_112_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) IN (ROW(1,NULL::int)::pz.pair, ROW(3,4)::pz.pair)) IS NULL;

-- name: cases_rows_114_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (1, 2, NULL::int, 3) IN (ROW(1,2,3)::pz.td);

-- name: cases_rows_114_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((1, 2, NULL::int, 3) IN (ROW(1,2,3)::pz.td));

-- name: cases_rows_114_null :many
-- expect: NN
SELECT 1 AS c WHERE ((1, 2, NULL::int, 3) IN (ROW(1,2,3)::pz.td)) IS NULL;

-- name: cases_rows_115_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (1, 2, NULL::int, 3) IN (ROW(1,2,3)::pz.td, ROW(1,2,4)::pz.td);

-- name: cases_rows_115_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((1, 2, NULL::int, 3) IN (ROW(1,2,3)::pz.td, ROW(1,2,4)::pz.td));

-- name: cases_rows_115_null :many
-- expect: NN
SELECT 1 AS c WHERE ((1, 2, NULL::int, 3) IN (ROW(1,2,3)::pz.td, ROW(1,2,4)::pz.td)) IS NULL;

-- name: cases_rows_116_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::record IN (ROW(1,NULL::int)::pz.pair::record, ROW(1,2)::pz.pairdom);

-- name: cases_rows_116_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::record IN (ROW(1,NULL::int)::pz.pair::record, ROW(1,2)::pz.pairdom));

-- name: cases_rows_116_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::record IN (ROW(1,NULL::int)::pz.pair::record, ROW(1,2)::pz.pairdom)) IS NULL;

-- name: cases_rows_117_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1,NULL::int)::record = ROW(1,NULL::int)::record;

-- name: cases_rows_117_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::record = ROW(1,NULL::int)::record);

-- name: cases_rows_117_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,NULL::int)::record = ROW(1,NULL::int)::record) IS NULL;

-- name: cases_rows_118_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IN (ROW(1,NULL::int)::record);

-- name: cases_rows_118_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IN (ROW(1,NULL::int)::record));

-- name: cases_rows_118_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) IN (ROW(1,NULL::int)::record)) IS NULL;

-- name: cases_rows_119_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int) IN (ROW(1,NULL::int)::pz.pair);

-- name: cases_rows_119_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int) IN (ROW(1,NULL::int)::pz.pair));

-- name: cases_rows_119_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int) IN (ROW(1,NULL::int)::pz.pair)) IS NULL;

-- name: cases_rows_120_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int));

-- name: cases_rows_120_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int)));

-- name: cases_rows_120_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair IN (ROW(1,NULL::int))) IS NULL;
