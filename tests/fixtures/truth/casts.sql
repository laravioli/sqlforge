-- limit data for casts
-- each constant condition P is checked as three queries: SELECT 1 AS c WHERE P,
-- ... WHERE NOT (P) and ... WHERE (P) IS NULL. The query of PostgreSQL's value of P
-- returns its one row (expect NN), the two others none (expect ⊥)

-- name: cases_cast_000_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::int IS NULL;

-- name: cases_cast_000_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::int IS NULL);

-- name: cases_cast_000_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::int IS NULL) IS NULL;

-- name: cases_cast_001_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::text::int IS NULL;

-- name: cases_cast_001_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::text::int IS NULL);

-- name: cases_cast_001_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::text::int IS NULL) IS NULL;

-- name: cases_cast_002_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ''::text IS NULL;

-- name: cases_cast_002_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (''::text IS NULL);

-- name: cases_cast_002_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (''::text IS NULL) IS NULL;

-- name: cases_cast_003_true :many
-- expect: ⊥
SELECT 1 AS c WHERE '{}'::int[] IS NULL;

-- name: cases_cast_003_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ('{}'::int[] IS NULL);

-- name: cases_cast_003_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('{}'::int[] IS NULL) IS NULL;

-- name: cases_cast_004_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ARRAY[NULL]::int[] IS NULL;

-- name: cases_cast_004_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ARRAY[NULL]::int[] IS NULL);

-- name: cases_cast_004_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ARRAY[NULL]::int[] IS NULL) IS NULL;

-- name: cases_cast_005_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::int[] IS NULL;

-- name: cases_cast_005_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::int[] IS NULL);

-- name: cases_cast_005_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::int[] IS NULL) IS NULL;

-- name: cases_cast_006_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 'null'::jsonb IS NULL;

-- name: cases_cast_006_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ('null'::jsonb IS NULL);

-- name: cases_cast_006_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('null'::jsonb IS NULL) IS NULL;

-- name: cases_cast_007_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ('{"a": null}'::jsonb -> 'a') IS NULL;

-- name: cases_cast_007_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (('{"a": null}'::jsonb -> 'a') IS NULL);

-- name: cases_cast_007_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('{"a": null}'::jsonb -> 'a') IS NULL) IS NULL;

-- name: cases_cast_008_true :many
-- expect: NN
SELECT 1 AS c WHERE NOW()::date IS NOT NULL;

-- name: cases_cast_008_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NOW()::date IS NOT NULL);

-- name: cases_cast_008_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NOW()::date IS NOT NULL) IS NULL;

-- name: cases_cast_009_true :many
-- expect: ⊥
SELECT 1 AS c WHERE CURRENT_DATE::timestamptz IS NULL;

-- name: cases_cast_009_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (CURRENT_DATE::timestamptz IS NULL);

-- name: cases_cast_009_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (CURRENT_DATE::timestamptz IS NULL) IS NULL;

-- name: cases_cast_010_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::pz.pair IS NULL;

-- name: cases_cast_010_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::pz.pair IS NULL);

-- name: cases_cast_010_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::pz.pair IS NULL) IS NULL;

-- name: cases_cast_011_true :many
-- expect: NN
SELECT 1 AS c WHERE '01'::int = '1'::int;

-- name: cases_cast_011_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('01'::int = '1'::int);

-- name: cases_cast_011_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('01'::int = '1'::int) IS NULL;

-- name: cases_cast_012_true :many
-- expect: NN
SELECT 1 AS c WHERE '01'::int = '1'::int AND NOT ('01' = '1');

-- name: cases_cast_012_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('01'::int = '1'::int AND NOT ('01' = '1'));

-- name: cases_cast_012_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('01'::int = '1'::int AND NOT ('01' = '1')) IS NULL;

-- name: cases_cast_013_true :many
-- expect: ⊥
SELECT 1 AS c WHERE '01'::text = '1'::text;

-- name: cases_cast_013_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ('01'::text = '1'::text);

-- name: cases_cast_013_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('01'::text = '1'::text) IS NULL;

-- name: cases_cast_014_true :many
-- expect: NN
SELECT 1 AS c WHERE 1.4::int = 1;

-- name: cases_cast_014_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1.4::int = 1);

-- name: cases_cast_014_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1.4::int = 1) IS NULL;

-- name: cases_cast_015_true :many
-- expect: NN
SELECT 1 AS c WHERE 1.5::int = 2;

-- name: cases_cast_015_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1.5::int = 2);

-- name: cases_cast_015_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1.5::int = 2) IS NULL;

-- name: cases_cast_016_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1.4::int = 1.4;

-- name: cases_cast_016_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (1.4::int = 1.4);

-- name: cases_cast_016_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1.4::int = 1.4) IS NULL;

-- name: cases_cast_017_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (1.4::int)::numeric = 1.4;

-- name: cases_cast_017_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((1.4::int)::numeric = 1.4);

-- name: cases_cast_017_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((1.4::int)::numeric = 1.4) IS NULL;

-- name: cases_cast_018_true :many
-- expect: NN
SELECT 1 AS c WHERE 9.5::numeric::int = 10;

-- name: cases_cast_018_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (9.5::numeric::int = 10);

-- name: cases_cast_018_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (9.5::numeric::int = 10) IS NULL;

-- name: cases_cast_019_true :many
-- expect: NN
SELECT 1 AS c WHERE '1e3'::float8::int = 1000;

-- name: cases_cast_019_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('1e3'::float8::int = 1000);

-- name: cases_cast_019_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('1e3'::float8::int = 1000) IS NULL;

-- name: cases_cast_020_true :many
-- expect: NN
SELECT 1 AS c WHERE 'abc'::varchar(2) = 'ab';

-- name: cases_cast_020_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('abc'::varchar(2) = 'ab');

-- name: cases_cast_020_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('abc'::varchar(2) = 'ab') IS NULL;

-- name: cases_cast_021_true :many
-- expect: NN
SELECT 1 AS c WHERE 'abc'::char(5) = 'abc';

-- name: cases_cast_021_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('abc'::char(5) = 'abc');

-- name: cases_cast_021_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('abc'::char(5) = 'abc') IS NULL;

-- name: cases_cast_022_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ('ab '::char(3))::text = 'ab ';

-- name: cases_cast_022_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (('ab '::char(3))::text = 'ab ');

-- name: cases_cast_022_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('ab '::char(3))::text = 'ab ') IS NULL;

-- name: cases_cast_023_true :many
-- expect: NN
SELECT 1 AS c WHERE 'ab '::char(3) = 'ab'::char(3);

-- name: cases_cast_023_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('ab '::char(3) = 'ab'::char(3));

-- name: cases_cast_023_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('ab '::char(3) = 'ab'::char(3)) IS NULL;

-- name: cases_cast_024_true :many
-- expect: ⊥
SELECT 1 AS c WHERE NULL::numeric::int = NULL::numeric::int;

-- name: cases_cast_024_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::numeric::int = NULL::numeric::int);

-- name: cases_cast_024_null :many
-- expect: NN
SELECT 1 AS c WHERE (NULL::numeric::int = NULL::numeric::int) IS NULL;

-- name: cases_cast_025_true :many
-- expect: NN
SELECT 1 AS c WHERE 'NaN'::float8 = 'NaN'::float8;

-- name: cases_cast_025_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('NaN'::float8 = 'NaN'::float8);

-- name: cases_cast_025_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('NaN'::float8 = 'NaN'::float8) IS NULL;

-- name: cases_cast_026_true :many
-- expect: NN
SELECT 1 AS c WHERE 'NaN'::float8 > 1e308;

-- name: cases_cast_026_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('NaN'::float8 > 1e308);

-- name: cases_cast_026_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('NaN'::float8 > 1e308) IS NULL;

-- name: cases_cast_027_true :many
-- expect: NN
SELECT 1 AS c WHERE 0::int::bool IS FALSE;

-- name: cases_cast_027_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (0::int::bool IS FALSE);

-- name: cases_cast_027_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (0::int::bool IS FALSE) IS NULL;

-- name: cases_cast_028_true :many
-- expect: NN
SELECT 1 AS c WHERE 1::bool;

-- name: cases_cast_028_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1::bool);

-- name: cases_cast_028_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1::bool) IS NULL;

-- name: cases_cast_029_true :many
-- expect: NN
SELECT 1 AS c WHERE '2026-01-01'::date < '2026-01-02'::date;

-- name: cases_cast_029_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('2026-01-01'::date < '2026-01-02'::date);

-- name: cases_cast_029_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('2026-01-01'::date < '2026-01-02'::date) IS NULL;

-- name: cases_cast_030_true :many
-- expect: NN
SELECT 1 AS c WHERE '2026-01-01'::date::text = '2026-01-01';

-- name: cases_cast_030_false :many
-- expect: NN
-- witness: SET LOCAL DateStyle = 'German'
-- note: a date's text follows the session's DateStyle: 01.01.2026 under German, so NOT (P) returns its row there, P's own query under ISO (corrected 2026-12-23, was ⊥)
SELECT 1 AS c WHERE NOT ('2026-01-01'::date::text = '2026-01-01');

-- name: cases_cast_030_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('2026-01-01'::date::text = '2026-01-01') IS NULL;

-- name: cases_cast_031_true :many
-- expect: NN
SELECT 1 AS c WHERE '1 day'::interval > '23 hours'::interval;

-- name: cases_cast_031_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('1 day'::interval > '23 hours'::interval);

-- name: cases_cast_031_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('1 day'::interval > '23 hours'::interval) IS NULL;

-- name: cases_cast_032_true :many
-- expect: NN
SELECT 1 AS c WHERE 'happy'::pz.mood > 'sad'::pz.mood;

-- name: cases_cast_032_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('happy'::pz.mood > 'sad'::pz.mood);

-- name: cases_cast_032_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('happy'::pz.mood > 'sad'::pz.mood) IS NULL;

-- name: cases_cast_033_true :many
-- expect: NN
SELECT 1 AS c WHERE 'happy'::pz.mood::text = 'happy';

-- name: cases_cast_033_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('happy'::pz.mood::text = 'happy');

-- name: cases_cast_033_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('happy'::pz.mood::text = 'happy') IS NULL;

-- name: cases_cast_034_true :many
-- expect: NN
SELECT 1 AS c WHERE 5::pz.posint > 0;

-- name: cases_cast_034_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (5::pz.posint > 0);

-- name: cases_cast_034_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (5::pz.posint > 0) IS NULL;

-- name: cases_cast_035_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1::pz.nnint IS NULL;

-- name: cases_cast_035_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (1::pz.nnint IS NULL);

-- name: cases_cast_035_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1::pz.nnint IS NULL) IS NULL;

-- name: cases_cast_036_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL, NULL)::pz.pair IS NULL;

-- name: cases_cast_036_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL, NULL)::pz.pair IS NULL);

-- name: cases_cast_036_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL, NULL)::pz.pair IS NULL) IS NULL;

-- name: cases_cast_037_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL, NULL)::pz.pair IS NOT NULL;

-- name: cases_cast_037_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(NULL, NULL)::pz.pair IS NOT NULL);

-- name: cases_cast_037_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL, NULL)::pz.pair IS NOT NULL) IS NULL;

-- name: cases_cast_038_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair IS NULL;

-- name: cases_cast_038_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair IS NULL);

-- name: cases_cast_038_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair IS NULL) IS NULL;

-- name: cases_cast_039_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair IS NOT NULL;

-- name: cases_cast_039_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair IS NOT NULL);

-- name: cases_cast_039_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair IS NOT NULL) IS NULL;

-- name: cases_cast_040_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL, NULL)::record IS NULL;

-- name: cases_cast_040_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL, NULL)::record IS NULL);

-- name: cases_cast_040_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL, NULL)::record IS NULL) IS NULL;

-- name: cases_cast_041_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL, NULL)::pz.pairdom IS NULL;

-- name: cases_cast_041_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL, NULL)::pz.pairdom IS NULL);

-- name: cases_cast_041_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL, NULL)::pz.pairdom IS NULL) IS NULL;

-- name: cases_cast_042_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(NULL, NULL)::text IS NULL;

-- name: cases_cast_042_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(NULL, NULL)::text IS NULL);

-- name: cases_cast_042_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL, NULL)::text IS NULL) IS NULL;

-- name: cases_cast_043_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL, NULL)::text = '(,)';

-- name: cases_cast_043_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL, NULL)::text = '(,)');

-- name: cases_cast_043_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL, NULL)::text = '(,)') IS NULL;

-- name: cases_cast_044_true :many
-- expect: NN
SELECT 1 AS c WHERE '(,)'::pz.pair IS NULL;

-- name: cases_cast_044_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('(,)'::pz.pair IS NULL);

-- name: cases_cast_044_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('(,)'::pz.pair IS NULL) IS NULL;

-- name: cases_cast_045_true :many
-- expect: ⊥
SELECT 1 AS c WHERE '(1,)'::pz.pair IS NOT NULL;

-- name: cases_cast_045_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ('(1,)'::pz.pair IS NOT NULL);

-- name: cases_cast_045_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('(1,)'::pz.pair IS NOT NULL) IS NULL;

-- name: cases_cast_046_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, 2, 3)::pz.td IS NULL;

-- name: cases_cast_046_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1, 2, 3)::pz.td IS NULL);

-- name: cases_cast_046_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, 2, 3)::pz.td IS NULL) IS NULL;

-- name: cases_cast_047_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(NULL, NULL, NULL)::pz.td IS NULL;

-- name: cases_cast_047_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(NULL, NULL, NULL)::pz.td IS NULL);

-- name: cases_cast_047_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(NULL, NULL, NULL)::pz.td IS NULL) IS NULL;

-- name: cases_cast_048_true :many
-- expect: NN
SELECT 1 AS c WHERE ('(,)'::pz.pair).a IS NULL;

-- name: cases_cast_048_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (('(,)'::pz.pair).a IS NULL);

-- name: cases_cast_048_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('(,)'::pz.pair).a IS NULL) IS NULL;

-- name: cases_cast_049_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair).b IS NULL;

-- name: cases_cast_049_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1, NULL)::pz.pair).b IS NULL);

-- name: cases_cast_049_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1, NULL)::pz.pair).b IS NULL) IS NULL;

-- name: cases_cast_050_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1.6, 2)::pz.pair).a = 2;

-- name: cases_cast_050_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1.6, 2)::pz.pair).a = 2);

-- name: cases_cast_050_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1.6, 2)::pz.pair).a = 2) IS NULL;

-- name: cases_cast_051_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(NULL, 2)::pz.pair).a IS NULL;

-- name: cases_cast_051_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(NULL, 2)::pz.pair).a IS NULL);

-- name: cases_cast_051_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(NULL, 2)::pz.pair).a IS NULL) IS NULL;

-- name: cases_cast_052_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, 2)).f1 = 1;

-- name: cases_cast_052_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(1, 2)).f1 = 1);

-- name: cases_cast_052_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(1, 2)).f1 = 1) IS NULL;

-- name: cases_cast_053_true :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(NULL::int, 2)).f1 IS NULL;

-- name: cases_cast_053_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((ROW(NULL::int, 2)).f1 IS NULL);

-- name: cases_cast_053_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((ROW(NULL::int, 2)).f1 IS NULL) IS NULL;

-- name: cases_cast_054_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair = ROW(1, NULL)::pz.pair;

-- name: cases_cast_054_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair = ROW(1, NULL)::pz.pair);

-- name: cases_cast_054_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair = ROW(1, NULL)::pz.pair) IS NULL;

-- name: cases_cast_055_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair < ROW(1, 2)::pz.pair;

-- name: cases_cast_055_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair < ROW(1, 2)::pz.pair);

-- name: cases_cast_055_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair < ROW(1, 2)::pz.pair) IS NULL;

-- name: cases_cast_056_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair > ROW(1, 2)::pz.pair;

-- name: cases_cast_056_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair > ROW(1, 2)::pz.pair);

-- name: cases_cast_056_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair > ROW(1, 2)::pz.pair) IS NULL;

-- name: cases_cast_057_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair IS DISTINCT FROM ROW(1, NULL)::pz.pair;

-- name: cases_cast_057_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair IS DISTINCT FROM ROW(1, NULL)::pz.pair);

-- name: cases_cast_057_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair IS DISTINCT FROM ROW(1, NULL)::pz.pair) IS NULL;

-- name: cases_cast_058_true :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: cannot compare dissimilar column types integer and unknown at record column 2
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair = ROW(1, NULL);

-- name: cases_cast_058_false :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: cannot compare dissimilar column types integer and unknown at record column 2
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair = ROW(1, NULL));

-- name: cases_cast_058_null :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: cannot compare dissimilar column types integer and unknown at record column 2
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair = ROW(1, NULL)) IS NULL;

-- name: cases_cast_059_true :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: cannot compare dissimilar column types unknown and integer at record column 2
SELECT 1 AS c WHERE ROW(1, NULL) = ROW(1, NULL)::pz.pair;

-- name: cases_cast_059_false :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: cannot compare dissimilar column types unknown and integer at record column 2
SELECT 1 AS c WHERE NOT (ROW(1, NULL) = ROW(1, NULL)::pz.pair);

-- name: cases_cast_059_null :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: cannot compare dissimilar column types unknown and integer at record column 2
SELECT 1 AS c WHERE (ROW(1, NULL) = ROW(1, NULL)::pz.pair) IS NULL;

-- name: cases_cast_060_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL) = ROW(1, NULL);

-- name: cases_cast_060_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL) = ROW(1, NULL));

-- name: cases_cast_060_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, NULL) = ROW(1, NULL)) IS NULL;

-- name: cases_cast_061_true :many
-- expect: NN
SELECT 1 AS c WHERE CASE ROW(1, NULL)::pz.pair WHEN ROW(1, NULL)::pz.pair THEN true ELSE false END;

-- name: cases_cast_061_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (CASE ROW(1, NULL)::pz.pair WHEN ROW(1, NULL)::pz.pair THEN true ELSE false END);

-- name: cases_cast_061_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (CASE ROW(1, NULL)::pz.pair WHEN ROW(1, NULL)::pz.pair THEN true ELSE false END) IS NULL;

-- name: cases_cast_062_true :many
-- expect: NN
SELECT 1 AS c WHERE NULLIF(ROW(1, NULL)::pz.pair, ROW(1, NULL)::pz.pair) IS NULL;

-- name: cases_cast_062_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULLIF(ROW(1, NULL)::pz.pair, ROW(1, NULL)::pz.pair) IS NULL);

-- name: cases_cast_062_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULLIF(ROW(1, NULL)::pz.pair, ROW(1, NULL)::pz.pair) IS NULL) IS NULL;

-- name: cases_cast_063_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair IN (ROW(1, NULL)::pz.pair);

-- name: cases_cast_063_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair IN (ROW(1, NULL)::pz.pair));

-- name: cases_cast_063_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair IN (ROW(1, NULL)::pz.pair)) IS NULL;

-- name: cases_cast_064_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair IN (ROW(1, NULL)::pz.pair, ROW(3, 4)::pz.pair);

-- name: cases_cast_064_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair IN (ROW(1, NULL)::pz.pair, ROW(3, 4)::pz.pair));

-- name: cases_cast_064_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair IN (ROW(1, NULL)::pz.pair, ROW(3, 4)::pz.pair)) IS NULL;

-- name: cases_cast_065_true :many
-- expect: ⊥
SELECT 1 AS c WHERE NULL::pz.pair IN (ROW(1, 2)::pz.pair);

-- name: cases_cast_065_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::pz.pair IN (ROW(1, 2)::pz.pair));

-- name: cases_cast_065_null :many
-- expect: NN
SELECT 1 AS c WHERE (NULL::pz.pair IN (ROW(1, 2)::pz.pair)) IS NULL;

-- name: cases_cast_066_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair = ANY (ARRAY[ROW(1, NULL)::pz.pair]);

-- name: cases_cast_066_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair = ANY (ARRAY[ROW(1, NULL)::pz.pair]));

-- name: cases_cast_066_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair = ANY (ARRAY[ROW(1, NULL)::pz.pair])) IS NULL;

-- name: cases_cast_067_true :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: could not identify an equality operator for type unknown
SELECT 1 AS c WHERE ROW(1, NULL) = ANY (ARRAY[ROW(1, NULL)]);

-- name: cases_cast_067_false :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: could not identify an equality operator for type unknown
SELECT 1 AS c WHERE NOT (ROW(1, NULL) = ANY (ARRAY[ROW(1, NULL)]));

-- name: cases_cast_067_null :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: could not identify an equality operator for type unknown
SELECT 1 AS c WHERE (ROW(1, NULL) = ANY (ARRAY[ROW(1, NULL)])) IS NULL;

-- name: cases_cast_068_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL)::pz.pair = ANY (SELECT 1, NULL::int);

-- name: cases_cast_068_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL)::pz.pair = ANY (SELECT 1, NULL::int));

-- name: cases_cast_068_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, NULL)::pz.pair = ANY (SELECT 1, NULL::int)) IS NULL;

-- name: cases_cast_069_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL) = ANY (SELECT 1, NULL::int);

-- name: cases_cast_069_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL) = ANY (SELECT 1, NULL::int));

-- name: cases_cast_069_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, NULL) = ANY (SELECT 1, NULL::int)) IS NULL;

-- name: cases_cast_070_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, 2) = (SELECT 1, 2);

-- name: cases_cast_070_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, 2) = (SELECT 1, 2));

-- name: cases_cast_070_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, 2) = (SELECT 1, 2)) IS NULL;

-- name: cases_cast_071_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, NULL::int) = (SELECT 1, NULL::int);

-- name: cases_cast_071_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, NULL::int) = (SELECT 1, NULL::int));

-- name: cases_cast_071_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, NULL::int) = (SELECT 1, NULL::int)) IS NULL;

-- name: cases_cast_072_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ROW(1, 2) = (SELECT 1, 2 WHERE false);

-- name: cases_cast_072_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, 2) = (SELECT 1, 2 WHERE false));

-- name: cases_cast_072_null :many
-- expect: NN
SELECT 1 AS c WHERE (ROW(1, 2) = (SELECT 1, 2 WHERE false)) IS NULL;

-- name: cases_cast_073_true :many
-- expect: NN
SELECT 1 AS c WHERE ROW(1, 2) <> (SELECT 3, NULL::int);

-- name: cases_cast_073_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ROW(1, 2) <> (SELECT 3, NULL::int));

-- name: cases_cast_073_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ROW(1, 2) <> (SELECT 3, NULL::int)) IS NULL;

-- name: cases_cast_074_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 = ANY (ARRAY[NULL]::int[]);

-- name: cases_cast_074_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ANY (ARRAY[NULL]::int[]));

-- name: cases_cast_074_null :many
-- expect: NN
SELECT 1 AS c WHERE (1 = ANY (ARRAY[NULL]::int[])) IS NULL;

-- name: cases_cast_075_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 = ANY ('{2,NULL}'::int[]);

-- name: cases_cast_075_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ANY ('{2,NULL}'::int[]));

-- name: cases_cast_075_null :many
-- expect: NN
SELECT 1 AS c WHERE (1 = ANY ('{2,NULL}'::int[])) IS NULL;

-- name: cases_cast_076_true :many
-- expect: NN
SELECT 1 AS c WHERE 1 = ANY ('{1,NULL}'::int[]);

-- name: cases_cast_076_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ANY ('{1,NULL}'::int[]));

-- name: cases_cast_076_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1 = ANY ('{1,NULL}'::int[])) IS NULL;

-- name: cases_cast_077_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 = ANY ('{}'::int[]);

-- name: cases_cast_077_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (1 = ANY ('{}'::int[]));

-- name: cases_cast_077_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1 = ANY ('{}'::int[])) IS NULL;

-- name: cases_cast_078_true :many
-- expect: ⊥
SELECT 1 AS c WHERE NULL::int = ANY ('{}'::int[]);

-- name: cases_cast_078_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (NULL::int = ANY ('{}'::int[]));

-- name: cases_cast_078_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::int = ANY ('{}'::int[])) IS NULL;

-- name: cases_cast_079_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::int = ALL ('{}'::int[]);

-- name: cases_cast_079_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::int = ALL ('{}'::int[]));

-- name: cases_cast_079_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::int = ALL ('{}'::int[])) IS NULL;

-- name: cases_cast_080_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 <> ALL ('{2,NULL}'::int[]);

-- name: cases_cast_080_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 <> ALL ('{2,NULL}'::int[]));

-- name: cases_cast_080_null :many
-- expect: NN
SELECT 1 AS c WHERE (1 <> ALL ('{2,NULL}'::int[])) IS NULL;

-- name: cases_cast_081_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 = ANY (NULL::int[]);

-- name: cases_cast_081_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ANY (NULL::int[]));

-- name: cases_cast_081_null :many
-- expect: NN
SELECT 1 AS c WHERE (1 = ANY (NULL::int[])) IS NULL;

-- name: cases_cast_082_true :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ANY ('{2,NULL}'::int[]));

-- name: cases_cast_082_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NOT (1 = ANY ('{2,NULL}'::int[])));

-- name: cases_cast_082_null :many
-- expect: NN
SELECT 1 AS c WHERE (NOT (1 = ANY ('{2,NULL}'::int[]))) IS NULL;

-- name: cases_cast_083_true :many
-- expect: NN
SELECT 1 AS c WHERE (1 = ANY ('{2,NULL}'::int[])) IS NULL;

-- name: cases_cast_083_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((1 = ANY ('{2,NULL}'::int[])) IS NULL);

-- name: cases_cast_083_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((1 = ANY ('{2,NULL}'::int[])) IS NULL) IS NULL;

-- name: cases_cast_084_true :many
-- expect: NN
SELECT 1 AS c WHERE (2 = ANY ('{1,NULL}'::int[])) IS NOT TRUE;

-- name: cases_cast_084_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((2 = ANY ('{1,NULL}'::int[])) IS NOT TRUE);

-- name: cases_cast_084_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((2 = ANY ('{1,NULL}'::int[])) IS NOT TRUE) IS NULL;

-- name: cases_cast_085_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 = ANY (ARRAY[(SELECT NULL::int)]);

-- name: cases_cast_085_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ANY (ARRAY[(SELECT NULL::int)]));

-- name: cases_cast_085_null :many
-- expect: NN
SELECT 1 AS c WHERE (1 = ANY (ARRAY[(SELECT NULL::int)])) IS NULL;

-- name: cases_cast_086_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 = ANY (ARRAY(SELECT NULL::int));

-- name: cases_cast_086_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (1 = ANY (ARRAY(SELECT NULL::int)));

-- name: cases_cast_086_null :many
-- expect: NN
SELECT 1 AS c WHERE (1 = ANY (ARRAY(SELECT NULL::int))) IS NULL;

-- name: cases_cast_087_true :many
-- expect: NN
SELECT 1 AS c WHERE 'abc'::text LIKE 'a%';

-- name: cases_cast_087_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('abc'::text LIKE 'a%');

-- name: cases_cast_087_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('abc'::text LIKE 'a%') IS NULL;

-- name: cases_cast_088_true :many
-- expect: ⊥
SELECT 1 AS c WHERE NULL::text LIKE 'a%';

-- name: cases_cast_088_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::text LIKE 'a%');

-- name: cases_cast_088_null :many
-- expect: NN
SELECT 1 AS c WHERE (NULL::text LIKE 'a%') IS NULL;

-- name: cases_cast_089_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 'abc' LIKE NULL::text;

-- name: cases_cast_089_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('abc' LIKE NULL::text);

-- name: cases_cast_089_null :many
-- expect: NN
SELECT 1 AS c WHERE ('abc' LIKE NULL::text) IS NULL;

-- name: cases_cast_090_true :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::text LIKE 'a%');

-- name: cases_cast_090_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NOT (NULL::text LIKE 'a%'));

-- name: cases_cast_090_null :many
-- expect: NN
SELECT 1 AS c WHERE (NOT (NULL::text LIKE 'a%')) IS NULL;

-- name: cases_cast_091_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ARRAY[1, 2]::int[] @> ARRAY[NULL]::int[];

-- name: cases_cast_091_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (ARRAY[1, 2]::int[] @> ARRAY[NULL]::int[]);

-- name: cases_cast_091_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ARRAY[1, 2]::int[] @> ARRAY[NULL]::int[]) IS NULL;

-- name: cases_cast_092_true :many
-- expect: NN
SELECT 1 AS c WHERE ARRAY[1, NULL]::int[] @> ARRAY[1];

-- name: cases_cast_092_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ARRAY[1, NULL]::int[] @> ARRAY[1]);

-- name: cases_cast_092_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (ARRAY[1, NULL]::int[] @> ARRAY[1]) IS NULL;

-- name: cases_cast_093_true :many
-- expect: ⊥
SELECT 1 AS c WHERE NULL::int[] @> ARRAY[1];

-- name: cases_cast_093_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::int[] @> ARRAY[1]);

-- name: cases_cast_093_null :many
-- expect: NN
SELECT 1 AS c WHERE (NULL::int[] @> ARRAY[1]) IS NULL;

-- name: cases_cast_094_true :many
-- expect: NN
SELECT 1 AS c WHERE '{"a": 1}'::jsonb ? 'a';

-- name: cases_cast_094_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ('{"a": 1}'::jsonb ? 'a');

-- name: cases_cast_094_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ('{"a": 1}'::jsonb ? 'a') IS NULL;

-- name: cases_cast_095_true :many
-- expect: ⊥
SELECT 1 AS c WHERE NULL::jsonb ? 'a';

-- name: cases_cast_095_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::jsonb ? 'a');

-- name: cases_cast_095_null :many
-- expect: NN
SELECT 1 AS c WHERE (NULL::jsonb ? 'a') IS NULL;

-- name: cases_cast_096_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ARRAY[1]::int[] && NULL::int[];

-- name: cases_cast_096_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (ARRAY[1]::int[] && NULL::int[]);

-- name: cases_cast_096_null :many
-- expect: NN
SELECT 1 AS c WHERE (ARRAY[1]::int[] && NULL::int[]) IS NULL;

-- name: cases_cast_097_true :many
-- expect: NN
SELECT 1 AS c WHERE NULLIF(1::text, '1') IS NULL;

-- name: cases_cast_097_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULLIF(1::text, '1') IS NULL);

-- name: cases_cast_097_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULLIF(1::text, '1') IS NULL) IS NULL;

-- name: cases_cast_098_true :many
-- expect: NN
SELECT 1 AS c WHERE NULLIF('1'::int, 1) IS NULL;

-- name: cases_cast_098_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULLIF('1'::int, 1) IS NULL);

-- name: cases_cast_098_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULLIF('1'::int, 1) IS NULL) IS NULL;

-- name: cases_cast_099_true :many
-- expect: NN
SELECT 1 AS c WHERE CASE '1'::int WHEN 1 THEN true END;

-- name: cases_cast_099_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (CASE '1'::int WHEN 1 THEN true END);

-- name: cases_cast_099_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (CASE '1'::int WHEN 1 THEN true END) IS NULL;

-- name: cases_cast_100_true :many
-- expect: NN
SELECT 1 AS c WHERE COALESCE(NULL::int, '2'::int) = 2;

-- name: cases_cast_100_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (COALESCE(NULL::int, '2'::int) = 2);

-- name: cases_cast_100_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (COALESCE(NULL::int, '2'::int) = 2) IS NULL;

-- name: cases_cast_101_true :many
-- expect: NN
SELECT 1 AS c WHERE GREATEST(NULL::int, 1::bigint) = 1;

-- name: cases_cast_101_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (GREATEST(NULL::int, 1::bigint) = 1);

-- name: cases_cast_101_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (GREATEST(NULL::int, 1::bigint) = 1) IS NULL;

-- name: cases_cast_102_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::bool IS NOT TRUE;

-- name: cases_cast_102_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::bool IS NOT TRUE);

-- name: cases_cast_102_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::bool IS NOT TRUE) IS NULL;

-- name: cases_cast_103_true :many
-- expect: NN
SELECT 1 AS c WHERE NULL::bool IS NOT FALSE;

-- name: cases_cast_103_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (NULL::bool IS NOT FALSE);

-- name: cases_cast_103_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NULL::bool IS NOT FALSE) IS NULL;

-- name: cases_cast_104_true :many
-- expect: NN
SELECT 1 AS c WHERE (NULL::int = 1) IS NOT TRUE;

-- name: cases_cast_104_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((NULL::int = 1) IS NOT TRUE);

-- name: cases_cast_104_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((NULL::int = 1) IS NOT TRUE) IS NULL;

-- name: cases_cast_105_true :many
-- expect: NN
SELECT 1 AS c WHERE (1 = 1) IS NOT FALSE;

-- name: cases_cast_105_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((1 = 1) IS NOT FALSE);

-- name: cases_cast_105_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((1 = 1) IS NOT FALSE) IS NULL;

-- name: cases_cast_106_true :many
-- expect: NN
SELECT 1 AS c WHERE (1 = 2) IS NOT TRUE;

-- name: cases_cast_106_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((1 = 2) IS NOT TRUE);

-- name: cases_cast_106_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((1 = 2) IS NOT TRUE) IS NULL;
