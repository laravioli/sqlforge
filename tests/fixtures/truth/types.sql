-- user types in row casts
-- dropped (PostgreSQL rejects them): cases_types_015: cannot cast type record to pair[]
-- each constant condition P is checked as three queries: SELECT 1 AS c WHERE P,
-- ... WHERE NOT (P) and ... WHERE (P) IS NULL. The query of PostgreSQL's value of P
-- returns its one row (expect NN), the two others none (expect ⊥)

-- name: cases_types_000_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int, NULL::int)::pz.pair IS NULL;

-- name: cases_types_000_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int, NULL::int)::pz.pair IS NULL);

-- name: cases_types_000_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, NULL::int)::pz.pair IS NULL) IS NULL;

-- name: cases_types_001_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int, NULL::int)::s2."Pair" IS NULL;

-- name: cases_types_001_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int, NULL::int)::s2."Pair" IS NULL);

-- name: cases_types_001_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, NULL::int)::s2."Pair" IS NULL) IS NULL;

-- name: cases_types_002_true :many
-- expect: NN
SELECT 1 AS c WHERE CAST(ROW(NULL::int, NULL::int) AS pz.pair) IS NULL;

-- name: cases_types_002_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (CAST(ROW(NULL::int, NULL::int) AS pz.pair) IS NULL);

-- name: cases_types_002_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (CAST(ROW(NULL::int, NULL::int) AS pz.pair) IS NULL) IS NULL;

-- name: cases_types_003_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int, NULL::text)::pz.mixed IS NULL;

-- name: cases_types_003_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int, NULL::text)::pz.mixed IS NULL);

-- name: cases_types_003_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, NULL::text)::pz.mixed IS NULL) IS NULL;

-- name: cases_types_004_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int, NULL::int)::pz.pair IS NOT NULL;

-- name: cases_types_004_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(NULL::int, NULL::int)::pz.pair IS NOT NULL);

-- name: cases_types_004_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, NULL::int)::pz.pair IS NOT NULL) IS NULL;

-- name: cases_types_005_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, NULL::int)::pz.pair)::text IS NULL;

-- name: cases_types_005_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((ROW(NULL::int, NULL::int)::pz.pair)::text IS NULL);

-- name: cases_types_005_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(NULL::int, NULL::int)::pz.pair)::text IS NULL) IS NULL;

-- name: cases_types_006_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ARRAY[ROW(NULL::int, NULL::int)::pz.pair] IS NULL;

-- name: cases_types_006_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ARRAY[ROW(NULL::int, NULL::int)::pz.pair] IS NULL);

-- name: cases_types_006_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ARRAY[ROW(NULL::int, NULL::int)::pz.pair] IS NULL) IS NULL;

-- name: cases_types_007_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int, NULL::int)::pz.pair::record IS NULL;

-- name: cases_types_007_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int, NULL::int)::pz.pair::record IS NULL);

-- name: cases_types_007_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, NULL::int)::pz.pair::record IS NULL) IS NULL;

-- name: cases_types_008_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL::int, NULL::int)::pz.pairdom IS NULL;

-- name: cases_types_008_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int, NULL::int)::pz.pairdom IS NULL);

-- name: cases_types_008_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL::int, NULL::int)::pz.pairdom IS NULL) IS NULL;

-- name: cases_types_009_true :many
-- expect: NN
SELECT 1 AS c WHERE '(,)'::pz.pair IS NULL;

-- name: cases_types_009_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('(,)'::pz.pair IS NULL);

-- name: cases_types_009_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('(,)'::pz.pair IS NULL) IS NULL;

-- name: cases_types_010_true :many
-- expect: ⊥
SELECT 1 AS c WHERE '(,)'::s2."Pair" IS NOT NULL;

-- name: cases_types_010_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ('(,)'::s2."Pair" IS NOT NULL);

-- name: cases_types_010_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('(,)'::s2."Pair" IS NOT NULL) IS NULL;

-- name: cases_types_011_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::pz.pair IS NULL;

-- name: cases_types_011_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::pz.pair IS NULL);

-- name: cases_types_011_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::pz.pair IS NULL) IS NULL;

-- name: cases_types_012_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL::int, NULL::int)::pz.pair IN (SELECT NULL::int, NULL::int);

-- name: cases_types_012_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL::int, NULL::int)::pz.pair IN (SELECT NULL::int, NULL::int));

-- name: cases_types_012_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(NULL::int, NULL::int)::pz.pair IN (SELECT NULL::int, NULL::int)) IS NULL;

-- name: cases_types_013_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, NULL::int)::pz.pair).b IS NULL;

-- name: cases_types_013_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1, NULL::int)::pz.pair).b IS NULL);

-- name: cases_types_013_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1, NULL::int)::pz.pair).b IS NULL) IS NULL;

-- name: cases_types_014_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, NULL::int)::s2."Pair").b IS NULL;

-- name: cases_types_014_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1, NULL::int)::s2."Pair").b IS NULL);

-- name: cases_types_014_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1, NULL::int)::s2."Pair").b IS NULL) IS NULL;
