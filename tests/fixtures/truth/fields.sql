-- field access on rows, casts and composites
-- dropped (PostgreSQL rejects them): cases_fields_009: could not identify column "f2" in record data type
-- each constant condition P is checked as three queries: SELECT 1 AS c WHERE P,
-- ... WHERE NOT (P) and ... WHERE (P) IS NULL. The query of PostgreSQL's value of P
-- returns its one row (expect NN), the two others none (expect ⊥)

-- name: cases_fields_000_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1,2)::record).f1 IS NULL;

-- name: cases_fields_000_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((ROW(1,2)::record).f1 IS NULL);

-- name: cases_fields_000_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1,2)::record).f1 IS NULL) IS NULL;

-- name: cases_fields_001_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::record).f2 IS NULL;

-- name: cases_fields_001_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1,NULL::int)::record).f2 IS NULL);

-- name: cases_fields_001_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1,NULL::int)::record).f2 IS NULL) IS NULL;

-- name: cases_fields_002_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair::record).b IS NULL;

-- name: cases_fields_002_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1,NULL::int)::pz.pair::record).b IS NULL);

-- name: cases_fields_002_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1,NULL::int)::pz.pair::record).b IS NULL) IS NULL;

-- name: cases_fields_003_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ((1,2)).f2 IS NULL;

-- name: cases_fields_003_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (((1,2)).f2 IS NULL);

-- name: cases_fields_003_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (((1,2)).f2 IS NULL) IS NULL;

-- name: cases_fields_004_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ((1,NULL::int)).f2 IS NOT NULL;

-- name: cases_fields_004_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (((1,NULL::int)).f2 IS NOT NULL);

-- name: cases_fields_004_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (((1,NULL::int)).f2 IS NOT NULL) IS NULL;

-- name: cases_fields_005_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pairdom).b IS NULL;

-- name: cases_fields_005_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1,NULL::int)::pz.pairdom).b IS NULL);

-- name: cases_fields_005_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1,NULL::int)::pz.pairdom).b IS NULL) IS NULL;

-- name: cases_fields_006_true :many
-- expect: NN
SELECT 1 AS c WHERE ('(1,)'::pz.pair).b IS NULL;

-- name: cases_fields_006_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (('(1,)'::pz.pair).b IS NULL);

-- name: cases_fields_006_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('(1,)'::pz.pair).b IS NULL) IS NULL;

-- name: cases_fields_007_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(ROW(1,2)::pz.pair, 3)).f1 IS NULL;

-- name: cases_fields_007_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((ROW(ROW(1,2)::pz.pair, 3)).f1 IS NULL);

-- name: cases_fields_007_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(ROW(1,2)::pz.pair, 3)).f1 IS NULL) IS NULL;

-- name: cases_fields_008_true :many
-- expect: NN
SELECT 1 AS c WHERE ((ROW(ROW(1,NULL::int)::pz.pair, 3)).f1).b IS NULL;

-- name: cases_fields_008_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (((ROW(ROW(1,NULL::int)::pz.pair, 3)).f1).b IS NULL);

-- name: cases_fields_008_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (((ROW(ROW(1,NULL::int)::pz.pair, 3)).f1).b IS NULL) IS NULL;

-- name: cases_fields_010_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1,NULL::int)::pz.pair).a = 1;

-- name: cases_fields_010_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1,NULL::int)::pz.pair).a = 1);

-- name: cases_fields_010_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1,NULL::int)::pz.pair).a = 1) IS NULL;

-- name: cases_fields_011_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(NULL::int,NULL::int)::pz.pair).a IS NULL;

-- name: cases_fields_011_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(NULL::int,NULL::int)::pz.pair).a IS NULL);

-- name: cases_fields_011_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(NULL::int,NULL::int)::pz.pair).a IS NULL) IS NULL;
