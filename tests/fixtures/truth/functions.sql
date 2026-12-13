-- limit data for functions, aggregates and set-returning functions
-- dropped (PostgreSQL rejects them): cases_functions_004: malformed multirange literal: "(,)"; cases_functions_034: function num_nonnulls() does not exist; cases_functions_166: subquery must return only one column
-- each constant condition P is checked as three queries: SELECT 1 AS c WHERE P,
-- ... WHERE NOT (P) and ... WHERE (P) IS NULL. The query of PostgreSQL's value of P
-- returns its one row (expect NN), the two others none (expect ⊥)

-- name: cases_functions_000_true :many
-- expect: NN
SELECT 1 AS c WHERE lower(NULL::text) IS NULL;

-- name: cases_functions_000_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (lower(NULL::text) IS NULL);

-- name: cases_functions_000_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (lower(NULL::text) IS NULL) IS NULL;

-- name: cases_functions_001_true :many
-- expect: ⊥
SELECT 1 AS c WHERE lower('A') IS NULL;

-- name: cases_functions_001_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (lower('A') IS NULL);

-- name: cases_functions_001_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (lower('A') IS NULL) IS NULL;

-- name: cases_functions_002_true :many
-- expect: NN
SELECT 1 AS c WHERE lower('empty'::int4range) IS NULL;

-- name: cases_functions_002_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (lower('empty'::int4range) IS NULL);

-- name: cases_functions_002_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (lower('empty'::int4range) IS NULL) IS NULL;

-- name: cases_functions_003_true :many
-- expect: NN
SELECT 1 AS c WHERE upper('[1,)'::int4range) IS NULL;

-- name: cases_functions_003_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (upper('[1,)'::int4range) IS NULL);

-- name: cases_functions_003_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (upper('[1,)'::int4range) IS NULL) IS NULL;

-- name: cases_functions_005_true :many
-- expect: ⊥
SELECT 1 AS c WHERE length('') IS NULL;

-- name: cases_functions_005_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (length('') IS NULL);

-- name: cases_functions_005_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (length('') IS NULL) IS NULL;

-- name: cases_functions_006_true :many
-- expect: NN
SELECT 1 AS c WHERE length(NULL::text) IS NULL;

-- name: cases_functions_006_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (length(NULL::text) IS NULL);

-- name: cases_functions_006_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (length(NULL::text) IS NULL) IS NULL;

-- name: cases_functions_007_true :many
-- expect: ⊥
SELECT 1 AS c WHERE concat(NULL, NULL) IS NULL;

-- name: cases_functions_007_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (concat(NULL, NULL) IS NULL);

-- name: cases_functions_007_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (concat(NULL, NULL) IS NULL) IS NULL;

-- name: cases_functions_008_true :many
-- expect: NN
SELECT 1 AS c WHERE concat(NULL::text, 1) = '1';

-- name: cases_functions_008_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (concat(NULL::text, 1) = '1');

-- name: cases_functions_008_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (concat(NULL::text, 1) = '1') IS NULL;

-- name: cases_functions_009_true :many
-- expect: NN
SELECT 1 AS c WHERE concat(VARIADIC NULL::text[]) IS NULL;

-- name: cases_functions_009_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (concat(VARIADIC NULL::text[]) IS NULL);

-- name: cases_functions_009_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (concat(VARIADIC NULL::text[]) IS NULL) IS NULL;

-- name: cases_functions_010_true :many
-- expect: ⊥
SELECT 1 AS c WHERE concat(VARIADIC ARRAY[NULL::text]) IS NULL;

-- name: cases_functions_010_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (concat(VARIADIC ARRAY[NULL::text]) IS NULL);

-- name: cases_functions_010_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (concat(VARIADIC ARRAY[NULL::text]) IS NULL) IS NULL;

-- name: cases_functions_011_true :many
-- expect: NN
SELECT 1 AS c WHERE concat_ws(NULL, 'a') IS NULL;

-- name: cases_functions_011_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (concat_ws(NULL, 'a') IS NULL);

-- name: cases_functions_011_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (concat_ws(NULL, 'a') IS NULL) IS NULL;

-- name: cases_functions_012_true :many
-- expect: ⊥
SELECT 1 AS c WHERE concat_ws(',', NULL) IS NULL;

-- name: cases_functions_012_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (concat_ws(',', NULL) IS NULL);

-- name: cases_functions_012_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (concat_ws(',', NULL) IS NULL) IS NULL;

-- name: cases_functions_013_true :many
-- expect: NN
SELECT 1 AS c WHERE concat_ws(',', NULL, NULL) = '';

-- name: cases_functions_013_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (concat_ws(',', NULL, NULL) = '');

-- name: cases_functions_013_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (concat_ws(',', NULL, NULL) = '') IS NULL;

-- name: cases_functions_014_true :many
-- expect: NN
SELECT 1 AS c WHERE format(NULL) IS NULL;

-- name: cases_functions_014_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (format(NULL) IS NULL);

-- name: cases_functions_014_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (format(NULL) IS NULL) IS NULL;

-- name: cases_functions_015_true :many
-- expect: ⊥
SELECT 1 AS c WHERE format('%s', NULL) IS NULL;

-- name: cases_functions_015_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (format('%s', NULL) IS NULL);

-- name: cases_functions_015_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (format('%s', NULL) IS NULL) IS NULL;

-- name: cases_functions_016_true :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: too few arguments for format()
SELECT 1 AS c WHERE format('%s', VARIADIC NULL::text[]) IS NULL;

-- name: cases_functions_016_false :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: too few arguments for format()
SELECT 1 AS c WHERE NOT (format('%s', VARIADIC NULL::text[]) IS NULL);

-- name: cases_functions_016_null :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: too few arguments for format()
SELECT 1 AS c WHERE (format('%s', VARIADIC NULL::text[]) IS NULL) IS NULL;

-- name: cases_functions_017_true :many
-- expect: ⊥
SELECT 1 AS c WHERE array_to_string('{1,NULL}'::int[], ',') IS NULL;

-- name: cases_functions_017_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (array_to_string('{1,NULL}'::int[], ',') IS NULL);

-- name: cases_functions_017_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_to_string('{1,NULL}'::int[], ',') IS NULL) IS NULL;

-- name: cases_functions_018_true :many
-- expect: NN
SELECT 1 AS c WHERE array_to_string(NULL::int[], ',') IS NULL;

-- name: cases_functions_018_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (array_to_string(NULL::int[], ',') IS NULL);

-- name: cases_functions_018_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_to_string(NULL::int[], ',') IS NULL) IS NULL;

-- name: cases_functions_019_true :many
-- expect: NN
SELECT 1 AS c WHERE array_to_string('{1}'::int[], NULL) IS NULL;

-- name: cases_functions_019_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (array_to_string('{1}'::int[], NULL) IS NULL);

-- name: cases_functions_019_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_to_string('{1}'::int[], NULL) IS NULL) IS NULL;

-- name: cases_functions_020_true :many
-- expect: ⊥
SELECT 1 AS c WHERE array_to_string('{1}'::int[], ',', NULL) IS NULL;

-- name: cases_functions_020_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (array_to_string('{1}'::int[], ',', NULL) IS NULL);

-- name: cases_functions_020_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_to_string('{1}'::int[], ',', NULL) IS NULL) IS NULL;

-- name: cases_functions_021_true :many
-- expect: NN
SELECT 1 AS c WHERE array_cat(NULL::int[], NULL::int[]) IS NULL;

-- name: cases_functions_021_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (array_cat(NULL::int[], NULL::int[]) IS NULL);

-- name: cases_functions_021_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_cat(NULL::int[], NULL::int[]) IS NULL) IS NULL;

-- name: cases_functions_022_true :many
-- expect: ⊥
SELECT 1 AS c WHERE array_cat(NULL::int[], '{1}') IS NULL;

-- name: cases_functions_022_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (array_cat(NULL::int[], '{1}') IS NULL);

-- name: cases_functions_022_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_cat(NULL::int[], '{1}') IS NULL) IS NULL;

-- name: cases_functions_023_true :many
-- expect: ⊥
SELECT 1 AS c WHERE array_append(NULL::int[], NULL::int) IS NULL;

-- name: cases_functions_023_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (array_append(NULL::int[], NULL::int) IS NULL);

-- name: cases_functions_023_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_append(NULL::int[], NULL::int) IS NULL) IS NULL;

-- name: cases_functions_024_true :many
-- expect: ⊥
SELECT 1 AS c WHERE array_prepend(NULL::int, NULL::int[]) IS NULL;

-- name: cases_functions_024_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (array_prepend(NULL::int, NULL::int[]) IS NULL);

-- name: cases_functions_024_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_prepend(NULL::int, NULL::int[]) IS NULL) IS NULL;

-- name: cases_functions_025_true :many
-- expect: NN
SELECT 1 AS c WHERE array_remove(NULL::int[], 1) IS NULL;

-- name: cases_functions_025_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (array_remove(NULL::int[], 1) IS NULL);

-- name: cases_functions_025_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_remove(NULL::int[], 1) IS NULL) IS NULL;

-- name: cases_functions_026_true :many
-- expect: ⊥
SELECT 1 AS c WHERE array_remove('{1}'::int[], NULL) IS NULL;

-- name: cases_functions_026_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (array_remove('{1}'::int[], NULL) IS NULL);

-- name: cases_functions_026_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_remove('{1}'::int[], NULL) IS NULL) IS NULL;

-- name: cases_functions_027_true :many
-- expect: NN
SELECT 1 AS c WHERE string_to_array(NULL, ',') IS NULL;

-- name: cases_functions_027_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (string_to_array(NULL, ',') IS NULL);

-- name: cases_functions_027_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (string_to_array(NULL, ',') IS NULL) IS NULL;

-- name: cases_functions_028_true :many
-- expect: ⊥
SELECT 1 AS c WHERE string_to_array('a,b', NULL) IS NULL;

-- name: cases_functions_028_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (string_to_array('a,b', NULL) IS NULL);

-- name: cases_functions_028_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (string_to_array('a,b', NULL) IS NULL) IS NULL;

-- name: cases_functions_029_true :many
-- expect: NN
SELECT 1 AS c WHERE array_length('{}'::int[], 1) IS NULL;

-- name: cases_functions_029_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (array_length('{}'::int[], 1) IS NULL);

-- name: cases_functions_029_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_length('{}'::int[], 1) IS NULL) IS NULL;

-- name: cases_functions_030_true :many
-- expect: ⊥
SELECT 1 AS c WHERE cardinality('{}'::int[]) IS NULL;

-- name: cases_functions_030_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (cardinality('{}'::int[]) IS NULL);

-- name: cases_functions_030_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (cardinality('{}'::int[]) IS NULL) IS NULL;

-- name: cases_functions_031_true :many
-- expect: NN
SELECT 1 AS c WHERE array_position('{1}'::int[], 2) IS NULL;

-- name: cases_functions_031_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (array_position('{1}'::int[], 2) IS NULL);

-- name: cases_functions_031_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (array_position('{1}'::int[], 2) IS NULL) IS NULL;

-- name: cases_functions_032_true :many
-- expect: NN
SELECT 1 AS c WHERE num_nulls(NULL, NULL) = 2;

-- name: cases_functions_032_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (num_nulls(NULL, NULL) = 2);

-- name: cases_functions_032_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (num_nulls(NULL, NULL) = 2) IS NULL;

-- name: cases_functions_033_true :many
-- expect: NN
SELECT 1 AS c WHERE num_nulls(VARIADIC NULL::int[]) IS NULL;

-- name: cases_functions_033_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (num_nulls(VARIADIC NULL::int[]) IS NULL);

-- name: cases_functions_033_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (num_nulls(VARIADIC NULL::int[]) IS NULL) IS NULL;

-- name: cases_functions_035_true :many
-- expect: ⊥
SELECT 1 AS c WHERE json_build_object('a', NULL) IS NULL;

-- name: cases_functions_035_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (json_build_object('a', NULL) IS NULL);

-- name: cases_functions_035_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (json_build_object('a', NULL) IS NULL) IS NULL;

-- name: cases_functions_036_true :many
-- expect: NN
SELECT 1 AS c WHERE jsonb_build_array(VARIADIC NULL::text[]) IS NULL;

-- name: cases_functions_036_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (jsonb_build_array(VARIADIC NULL::text[]) IS NULL);

-- name: cases_functions_036_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (jsonb_build_array(VARIADIC NULL::text[]) IS NULL) IS NULL;

-- name: cases_functions_037_true :many
-- expect: NN
SELECT 1 AS c WHERE quote_nullable(NULL) = 'NULL';

-- name: cases_functions_037_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (quote_nullable(NULL) = 'NULL');

-- name: cases_functions_037_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (quote_nullable(NULL) = 'NULL') IS NULL;

-- name: cases_functions_038_true :many
-- expect: ⊥
SELECT 1 AS c WHERE pg_typeof(NULL::int) IS NULL;

-- name: cases_functions_038_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (pg_typeof(NULL::int) IS NULL);

-- name: cases_functions_038_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (pg_typeof(NULL::int) IS NULL) IS NULL;

-- name: cases_functions_039_true :many
-- expect: ⊥
SELECT 1 AS c WHERE md5('') IS NULL;

-- name: cases_functions_039_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (md5('') IS NULL);

-- name: cases_functions_039_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (md5('') IS NULL) IS NULL;

-- name: cases_functions_040_true :many
-- expect: NN
SELECT 1 AS c WHERE split_part('a', ',', 5) = '';

-- name: cases_functions_040_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (split_part('a', ',', 5) = '');

-- name: cases_functions_040_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (split_part('a', ',', 5) = '') IS NULL;

-- name: cases_functions_041_true :many
-- expect: ⊥
SELECT 1 AS c WHERE substr('abc', 5) IS NULL;

-- name: cases_functions_041_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (substr('abc', 5) IS NULL);

-- name: cases_functions_041_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (substr('abc', 5) IS NULL) IS NULL;

-- name: cases_functions_042_true :many
-- expect: NN
SELECT 1 AS c WHERE substring('abc' FROM 'z') IS NULL;

-- name: cases_functions_042_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (substring('abc' FROM 'z') IS NULL);

-- name: cases_functions_042_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (substring('abc' FROM 'z') IS NULL) IS NULL;

-- name: cases_functions_043_true :many
-- expect: NN
SELECT 1 AS c WHERE substring('abc' FROM 5 FOR 1) = '';

-- name: cases_functions_043_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (substring('abc' FROM 5 FOR 1) = '');

-- name: cases_functions_043_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (substring('abc' FROM 5 FOR 1) = '') IS NULL;

-- name: cases_functions_044_true :many
-- expect: ⊥
SELECT 1 AS c WHERE regexp_replace('a', 'b', 'c') IS NULL;

-- name: cases_functions_044_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (regexp_replace('a', 'b', 'c') IS NULL);

-- name: cases_functions_044_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (regexp_replace('a', 'b', 'c') IS NULL) IS NULL;

-- name: cases_functions_045_true :many
-- expect: NN
SELECT 1 AS c WHERE regexp_substr('a', 'b') IS NULL;

-- name: cases_functions_045_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (regexp_substr('a', 'b') IS NULL);

-- name: cases_functions_045_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (regexp_substr('a', 'b') IS NULL) IS NULL;

-- name: cases_functions_046_true :many
-- expect: NN
SELECT 1 AS c WHERE regexp_like('a', 'a', NULL) IS NULL;

-- name: cases_functions_046_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (regexp_like('a', 'a', NULL) IS NULL);

-- name: cases_functions_046_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (regexp_like('a', 'a', NULL) IS NULL) IS NULL;

-- name: cases_functions_047_true :many
-- expect: NN
SELECT 1 AS c WHERE regexp_like('a', 'A', 'i');

-- name: cases_functions_047_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (regexp_like('a', 'A', 'i'));

-- name: cases_functions_047_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (regexp_like('a', 'A', 'i')) IS NULL;

-- name: cases_functions_048_true :many
-- expect: NN
SELECT 1 AS c WHERE ('a' ~ NULL) IS NULL;

-- name: cases_functions_048_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (('a' ~ NULL) IS NULL);

-- name: cases_functions_048_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('a' ~ NULL) IS NULL) IS NULL;

-- name: cases_functions_049_true :many
-- expect: NN
SELECT 1 AS c WHERE starts_with(NULL, 'a') IS NULL;

-- name: cases_functions_049_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (starts_with(NULL, 'a') IS NULL);

-- name: cases_functions_049_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (starts_with(NULL, 'a') IS NULL) IS NULL;

-- name: cases_functions_050_true :many
-- expect: NN
SELECT 1 AS c WHERE round(NULL::numeric, 2) IS NULL;

-- name: cases_functions_050_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (round(NULL::numeric, 2) IS NULL);

-- name: cases_functions_050_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (round(NULL::numeric, 2) IS NULL) IS NULL;

-- name: cases_functions_051_true :many
-- expect: ⊥
SELECT 1 AS c WHERE round('NaN'::numeric, 2) IS NULL;

-- name: cases_functions_051_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (round('NaN'::numeric, 2) IS NULL);

-- name: cases_functions_051_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (round('NaN'::numeric, 2) IS NULL) IS NULL;

-- name: cases_functions_052_true :many
-- expect: ⊥
SELECT 1 AS c WHERE abs('-Infinity'::float8) IS NULL;

-- name: cases_functions_052_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (abs('-Infinity'::float8) IS NULL);

-- name: cases_functions_052_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (abs('-Infinity'::float8) IS NULL) IS NULL;

-- name: cases_functions_053_true :many
-- expect: ⊥
SELECT 1 AS c WHERE sqrt('NaN'::float8) IS NULL;

-- name: cases_functions_053_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (sqrt('NaN'::float8) IS NULL);

-- name: cases_functions_053_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (sqrt('NaN'::float8) IS NULL) IS NULL;

-- name: cases_functions_054_true :many
-- expect: NN
SELECT 1 AS c WHERE scale('NaN'::numeric) IS NULL;

-- name: cases_functions_054_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (scale('NaN'::numeric) IS NULL);

-- name: cases_functions_054_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (scale('NaN'::numeric) IS NULL) IS NULL;

-- name: cases_functions_055_true :many
-- expect: ⊥
SELECT 1 AS c WHERE trim_scale('NaN'::numeric) IS NULL;

-- name: cases_functions_055_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (trim_scale('NaN'::numeric) IS NULL);

-- name: cases_functions_055_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (trim_scale('NaN'::numeric) IS NULL) IS NULL;

-- name: cases_functions_056_true :many
-- expect: ⊥
SELECT 1 AS c WHERE width_bucket(5, 0, 10, 2) IS NULL;

-- name: cases_functions_056_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (width_bucket(5, 0, 10, 2) IS NULL);

-- name: cases_functions_056_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (width_bucket(5, 0, 10, 2) IS NULL) IS NULL;

-- name: cases_functions_057_true :many
-- expect: NN
SELECT 1 AS c WHERE extract(month FROM 'infinity'::timestamptz) IS NULL;

-- name: cases_functions_057_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (extract(month FROM 'infinity'::timestamptz) IS NULL);

-- name: cases_functions_057_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (extract(month FROM 'infinity'::timestamptz) IS NULL) IS NULL;

-- name: cases_functions_058_true :many
-- expect: ⊥
SELECT 1 AS c WHERE extract(year FROM 'infinity'::timestamptz) IS NULL;

-- name: cases_functions_058_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (extract(year FROM 'infinity'::timestamptz) IS NULL);

-- name: cases_functions_058_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (extract(year FROM 'infinity'::timestamptz) IS NULL) IS NULL;

-- name: cases_functions_059_true :many
-- expect: ⊥
SELECT 1 AS c WHERE extract(epoch FROM '-infinity'::timestamp) IS NULL;

-- name: cases_functions_059_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (extract(epoch FROM '-infinity'::timestamp) IS NULL);

-- name: cases_functions_059_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (extract(epoch FROM '-infinity'::timestamp) IS NULL) IS NULL;

-- name: cases_functions_060_true :many
-- expect: ⊥
SELECT 1 AS c WHERE date_part('year', 'infinity'::date) IS NULL;

-- name: cases_functions_060_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (date_part('year', 'infinity'::date) IS NULL);

-- name: cases_functions_060_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (date_part('year', 'infinity'::date) IS NULL) IS NULL;

-- name: cases_functions_061_true :many
-- expect: NN
SELECT 1 AS c WHERE date_part('day', 'infinity'::date) IS NULL;

-- name: cases_functions_061_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (date_part('day', 'infinity'::date) IS NULL);

-- name: cases_functions_061_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (date_part('day', 'infinity'::date) IS NULL) IS NULL;

-- name: cases_functions_062_true :many
-- expect: NN
SELECT 1 AS c WHERE extract(hour FROM NULL::time) IS NULL;

-- name: cases_functions_062_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (extract(hour FROM NULL::time) IS NULL);

-- name: cases_functions_062_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (extract(hour FROM NULL::time) IS NULL) IS NULL;

-- name: cases_functions_063_true :many
-- expect: NN
SELECT 1 AS c WHERE to_char('infinity'::timestamp, 'YYYY') IS NULL;

-- name: cases_functions_063_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (to_char('infinity'::timestamp, 'YYYY') IS NULL);

-- name: cases_functions_063_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (to_char('infinity'::timestamp, 'YYYY') IS NULL) IS NULL;

-- name: cases_functions_064_true :many
-- expect: NN
SELECT 1 AS c WHERE to_char(now(), '') IS NULL;

-- name: cases_functions_064_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (to_char(now(), '') IS NULL);

-- name: cases_functions_064_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (to_char(now(), '') IS NULL) IS NULL;

-- name: cases_functions_065_true :many
-- expect: ⊥
SELECT 1 AS c WHERE date_trunc('day', 'infinity'::timestamptz) IS NULL;

-- name: cases_functions_065_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (date_trunc('day', 'infinity'::timestamptz) IS NULL);

-- name: cases_functions_065_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (date_trunc('day', 'infinity'::timestamptz) IS NULL) IS NULL;

-- name: cases_functions_066_true :many
-- expect: ⊥
SELECT 1 AS c WHERE age('infinity'::timestamp, '2020-01-01') IS NULL;

-- name: cases_functions_066_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (age('infinity'::timestamp, '2020-01-01') IS NULL);

-- name: cases_functions_066_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (age('infinity'::timestamp, '2020-01-01') IS NULL) IS NULL;

-- name: cases_functions_067_true :many
-- expect: ⊥
SELECT 1 AS c WHERE make_interval(days => 1) IS NULL;

-- name: cases_functions_067_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (make_interval(days => 1) IS NULL);

-- name: cases_functions_067_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (make_interval(days => 1) IS NULL) IS NULL;

-- name: cases_functions_068_true :many
-- expect: NN
SELECT 1 AS c WHERE make_interval(days => NULL) IS NULL;

-- name: cases_functions_068_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (make_interval(days => NULL) IS NULL);

-- name: cases_functions_068_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (make_interval(days => NULL) IS NULL) IS NULL;

-- name: cases_functions_069_true :many
-- expect: ⊥
SELECT 1 AS c WHERE isfinite('infinity'::date);

-- name: cases_functions_069_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (isfinite('infinity'::date));

-- name: cases_functions_069_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (isfinite('infinity'::date)) IS NULL;

-- name: cases_functions_070_true :many
-- expect: NN
SELECT 1 AS c WHERE jsonb_set('{}'::jsonb, '{a}', NULL) IS NULL;

-- name: cases_functions_070_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (jsonb_set('{}'::jsonb, '{a}', NULL) IS NULL);

-- name: cases_functions_070_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (jsonb_set('{}'::jsonb, '{a}', NULL) IS NULL) IS NULL;

-- name: cases_functions_071_true :many
-- expect: ⊥
SELECT 1 AS c WHERE jsonb_set('{"a":1}'::jsonb, '{b,c}', '1') IS NULL;

-- name: cases_functions_071_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (jsonb_set('{"a":1}'::jsonb, '{b,c}', '1') IS NULL);

-- name: cases_functions_071_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (jsonb_set('{"a":1}'::jsonb, '{b,c}', '1') IS NULL) IS NULL;

-- name: cases_functions_072_true :many
-- expect: ⊥
SELECT 1 AS c WHERE jsonb_typeof('null') IS NULL;

-- name: cases_functions_072_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (jsonb_typeof('null') IS NULL);

-- name: cases_functions_072_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (jsonb_typeof('null') IS NULL) IS NULL;

-- name: cases_functions_073_true :many
-- expect: NN
SELECT 1 AS c WHERE json_typeof(NULL::json) IS NULL;

-- name: cases_functions_073_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (json_typeof(NULL::json) IS NULL);

-- name: cases_functions_073_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (json_typeof(NULL::json) IS NULL) IS NULL;

-- name: cases_functions_074_true :many
-- expect: NN
SELECT 1 AS c WHERE jsonb_array_length('[]') = 0;

-- name: cases_functions_074_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (jsonb_array_length('[]') = 0);

-- name: cases_functions_074_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (jsonb_array_length('[]') = 0) IS NULL;

-- name: cases_functions_075_true :many
-- expect: NN
SELECT 1 AS c WHERE to_jsonb(NULL::int) IS NULL;

-- name: cases_functions_075_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (to_jsonb(NULL::int) IS NULL);

-- name: cases_functions_075_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (to_jsonb(NULL::int) IS NULL) IS NULL;

-- name: cases_functions_076_true :many
-- expect: ⊥
SELECT 1 AS c WHERE row_to_json(ROW(NULL)) IS NULL;

-- name: cases_functions_076_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (row_to_json(ROW(NULL)) IS NULL);

-- name: cases_functions_076_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (row_to_json(ROW(NULL)) IS NULL) IS NULL;

-- name: cases_functions_077_true :many
-- expect: NN
SELECT 1 AS c WHERE jsonb_strip_nulls('{"a":null}') = '{}';

-- name: cases_functions_077_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (jsonb_strip_nulls('{"a":null}') = '{}');

-- name: cases_functions_077_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (jsonb_strip_nulls('{"a":null}') = '{}') IS NULL;

-- name: cases_functions_078_true :many
-- expect: NN
SELECT 1 AS c WHERE current_setting('nope.nope', true) IS NULL;

-- name: cases_functions_078_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (current_setting('nope.nope', true) IS NULL);

-- name: cases_functions_078_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (current_setting('nope.nope', true) IS NULL) IS NULL;

-- name: cases_functions_079_true :many
-- expect: ⊥
SELECT 1 AS c WHERE now() IS NULL;

-- name: cases_functions_079_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (now() IS NULL);

-- name: cases_functions_079_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (now() IS NULL) IS NULL;

-- name: cases_functions_080_true :many
-- expect: ⊥
SELECT 1 AS c WHERE current_user IS NULL;

-- name: cases_functions_080_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (current_user IS NULL);

-- name: cases_functions_080_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (current_user IS NULL) IS NULL;

-- name: cases_functions_081_true :many
-- expect: ⊥
SELECT 1 AS c WHERE current_schema IS NULL;

-- name: cases_functions_081_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (current_schema IS NULL);

-- name: cases_functions_081_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (current_schema IS NULL) IS NULL;

-- name: cases_functions_082_true :many
-- expect: ⊥
SELECT 1 AS c WHERE gen_random_uuid() IS NULL;

-- name: cases_functions_082_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (gen_random_uuid() IS NULL);

-- name: cases_functions_082_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (gen_random_uuid() IS NULL) IS NULL;

-- name: cases_functions_083_true :many
-- expect: NN
SELECT 1 AS c WHERE now() = now();

-- name: cases_functions_083_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (now() = now());

-- name: cases_functions_083_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (now() = now()) IS NULL;

-- name: cases_functions_084_true :many
-- note: volatile: its value changes from one evaluation to the next
SELECT 1 AS c WHERE random() = random();

-- name: cases_functions_084_false :many
-- note: volatile: its value changes from one evaluation to the next
SELECT 1 AS c WHERE NOT (random() = random());

-- name: cases_functions_084_null :many
-- note: volatile: its value changes from one evaluation to the next
SELECT 1 AS c WHERE (random() = random()) IS NULL;

-- name: cases_functions_085_true :many
-- note: volatile: its value changes from one evaluation to the next
SELECT 1 AS c WHERE clock_timestamp() = clock_timestamp();

-- name: cases_functions_085_false :many
-- note: volatile: its value changes from one evaluation to the next
SELECT 1 AS c WHERE NOT (clock_timestamp() = clock_timestamp());

-- name: cases_functions_085_null :many
-- note: volatile: its value changes from one evaluation to the next
SELECT 1 AS c WHERE (clock_timestamp() = clock_timestamp()) IS NULL;

-- name: cases_functions_086_true :many
-- expect: NN
SELECT 1 AS c WHERE lower('ABC') = lower('ABC');

-- name: cases_functions_086_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (lower('ABC') = lower('ABC'));

-- name: cases_functions_086_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (lower('ABC') = lower('ABC')) IS NULL;

-- name: cases_functions_087_true :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: division by zero
SELECT 1 AS c WHERE (1 % 0) IS NULL;

-- name: cases_functions_087_false :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: division by zero
SELECT 1 AS c WHERE NOT ((1 % 0) IS NULL);

-- name: cases_functions_087_null :many
-- expect: ⊥
-- note: no truth table, PostgreSQL gives error: division by zero
SELECT 1 AS c WHERE ((1 % 0) IS NULL) IS NULL;

-- name: cases_functions_088_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ('2024-01-01 10:00+00'::timestamptz AT TIME ZONE 'UTC') IS NULL;

-- name: cases_functions_088_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (('2024-01-01 10:00+00'::timestamptz AT TIME ZONE 'UTC') IS NULL);

-- name: cases_functions_088_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('2024-01-01 10:00+00'::timestamptz AT TIME ZONE 'UTC') IS NULL) IS NULL;

-- name: cases_functions_089_true :many
-- expect: NN
SELECT 1 AS c WHERE (NULL::timestamptz AT TIME ZONE 'UTC') IS NULL;

-- name: cases_functions_089_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((NULL::timestamptz AT TIME ZONE 'UTC') IS NULL);

-- name: cases_functions_089_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((NULL::timestamptz AT TIME ZONE 'UTC') IS NULL) IS NULL;

-- name: cases_functions_090_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ('a' COLLATE "C") IS NULL;

-- name: cases_functions_090_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (('a' COLLATE "C") IS NULL);

-- name: cases_functions_090_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('a' COLLATE "C") IS NULL) IS NULL;

-- name: cases_functions_091_true :many
-- expect: NN
SELECT 1 AS c WHERE ('{"a":1}'::jsonb ->> 'b') IS NULL;

-- name: cases_functions_091_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (('{"a":1}'::jsonb ->> 'b') IS NULL);

-- name: cases_functions_091_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('{"a":1}'::jsonb ->> 'b') IS NULL) IS NULL;

-- name: cases_functions_092_true :many
-- expect: ⊥
SELECT 1 AS c WHERE ('{"a":null}'::jsonb -> 'a') IS NULL;

-- name: cases_functions_092_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (('{"a":null}'::jsonb -> 'a') IS NULL);

-- name: cases_functions_092_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('{"a":null}'::jsonb -> 'a') IS NULL) IS NULL;

-- name: cases_functions_093_true :many
-- expect: NN
SELECT 1 AS c WHERE ('{"a":null}'::jsonb ->> 'a') IS NULL;

-- name: cases_functions_093_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (('{"a":null}'::jsonb ->> 'a') IS NULL);

-- name: cases_functions_093_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('{"a":null}'::jsonb ->> 'a') IS NULL) IS NULL;

-- name: cases_functions_094_true :many
-- expect: NN
SELECT 1 AS c WHERE (NULL::jsonb -> 'a') IS NULL;

-- name: cases_functions_094_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((NULL::jsonb -> 'a') IS NULL);

-- name: cases_functions_094_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((NULL::jsonb -> 'a') IS NULL) IS NULL;

-- name: cases_functions_095_true :many
-- expect: NN
SELECT 1 AS c WHERE ('{"a":1}'::jsonb -> NULL::text) IS NULL;

-- name: cases_functions_095_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (('{"a":1}'::jsonb -> NULL::text) IS NULL);

-- name: cases_functions_095_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('{"a":1}'::jsonb -> NULL::text) IS NULL) IS NULL;

-- name: cases_functions_096_true :many
-- expect: NN
SELECT 1 AS c WHERE ('[1]'::jsonb ->> 0) = '1';

-- name: cases_functions_096_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (('[1]'::jsonb ->> 0) = '1');

-- name: cases_functions_096_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('[1]'::jsonb ->> 0) = '1') IS NULL;

-- name: cases_functions_097_true :many
-- expect: NN
SELECT 1 AS c WHERE ('{"a":{"b":1}}'::jsonb #>> '{a,b}') = '1';

-- name: cases_functions_097_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (('{"a":{"b":1}}'::jsonb #>> '{a,b}') = '1');

-- name: cases_functions_097_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('{"a":{"b":1}}'::jsonb #>> '{a,b}') = '1') IS NULL;

-- name: cases_functions_098_true :many
-- expect: NN
SELECT 1 AS c WHERE ('{"a":1}'::jsonb #> '{x}') IS NULL;

-- name: cases_functions_098_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (('{"a":1}'::jsonb #> '{x}') IS NULL);

-- name: cases_functions_098_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (('{"a":1}'::jsonb #> '{x}') IS NULL) IS NULL;

-- name: cases_functions_099_true :many
-- expect: NN
SELECT 1 AS c WHERE json_extract_path('{"a":1}', 'a', NULL) IS NULL;

-- name: cases_functions_099_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (json_extract_path('{"a":1}', 'a', NULL) IS NULL);

-- name: cases_functions_099_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (json_extract_path('{"a":1}', 'a', NULL) IS NULL) IS NULL;

-- name: cases_functions_100_true :many
-- expect: NN
SELECT 1 AS c WHERE fx.strict_id(NULL) IS NULL;

-- name: cases_functions_100_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (fx.strict_id(NULL) IS NULL);

-- name: cases_functions_100_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (fx.strict_id(NULL) IS NULL) IS NULL;

-- name: cases_functions_101_true :many
-- expect: ⊥
SELECT 1 AS c WHERE fx.strict_id(1) IS NULL;

-- name: cases_functions_101_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (fx.strict_id(1) IS NULL);

-- name: cases_functions_101_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (fx.strict_id(1) IS NULL) IS NULL;

-- name: cases_functions_102_true :many
-- expect: NN
SELECT 1 AS c WHERE fx.maybe(1) IS NULL;

-- name: cases_functions_102_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (fx.maybe(1) IS NULL);

-- name: cases_functions_102_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (fx.maybe(1) IS NULL) IS NULL;

-- name: cases_functions_103_true :many
-- expect: ⊥
SELECT 1 AS c WHERE fx.lenient(NULL) IS NULL;

-- name: cases_functions_103_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (fx.lenient(NULL) IS NULL);

-- name: cases_functions_103_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (fx.lenient(NULL) IS NULL) IS NULL;

-- name: cases_functions_104_true :many
-- expect: ⊥
SELECT 1 AS c WHERE fx.packed(1, NULL) IS NULL;

-- name: cases_functions_104_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (fx.packed(1, NULL) IS NULL);

-- name: cases_functions_104_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (fx.packed(1, NULL) IS NULL) IS NULL;

-- name: cases_functions_105_true :many
-- expect: NN
SELECT 1 AS c WHERE fx.packed(NULL, 1) IS NULL;

-- name: cases_functions_105_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (fx.packed(NULL, 1) IS NULL);

-- name: cases_functions_105_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (fx.packed(NULL, 1) IS NULL) IS NULL;

-- name: cases_functions_106_true :many
-- expect: NN
SELECT 1 AS c WHERE fx.packed(1, VARIADIC NULL::int[]) IS NULL;

-- name: cases_functions_106_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (fx.packed(1, VARIADIC NULL::int[]) IS NULL);

-- name: cases_functions_106_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (fx.packed(1, VARIADIC NULL::int[]) IS NULL) IS NULL;

-- name: cases_functions_107_true :many
-- note: volatile: its value changes from one evaluation to the next
SELECT 1 AS c WHERE fx.vol(1) = fx.vol(1);

-- name: cases_functions_107_false :many
-- note: volatile: its value changes from one evaluation to the next
SELECT 1 AS c WHERE NOT (fx.vol(1) = fx.vol(1));

-- name: cases_functions_107_null :many
-- note: volatile: its value changes from one evaluation to the next
SELECT 1 AS c WHERE (fx.vol(1) = fx.vol(1)) IS NULL;

-- name: cases_functions_108_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT v FROM fx.one()) = 7;

-- name: cases_functions_108_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT v FROM fx.one()) = 7);

-- name: cases_functions_108_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT v FROM fx.one()) = 7) IS NULL;

-- name: cases_functions_109_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT count(*) FROM pz.t1 WHERE false) IS NULL;

-- name: cases_functions_109_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT count(*) FROM pz.t1 WHERE false) IS NULL);

-- name: cases_functions_109_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT count(*) FROM pz.t1 WHERE false) IS NULL) IS NULL;

-- name: cases_functions_110_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT count(*) FROM pz.t1 WHERE false) = 0;

-- name: cases_functions_110_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT count(*) FROM pz.t1 WHERE false) = 0);

-- name: cases_functions_110_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT count(*) FROM pz.t1 WHERE false) = 0) IS NULL;

-- name: cases_functions_111_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT max(1) FROM pz.t1 WHERE false) IS NULL;

-- name: cases_functions_111_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT max(1) FROM pz.t1 WHERE false) IS NULL);

-- name: cases_functions_111_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT max(1) FROM pz.t1 WHERE false) IS NULL) IS NULL;

-- name: cases_functions_112_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT max(1) FROM (SELECT 1) s) IS NULL;

-- name: cases_functions_112_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT max(1) FROM (SELECT 1) s) IS NULL);

-- name: cases_functions_112_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT max(1) FROM (SELECT 1) s) IS NULL) IS NULL;

-- name: cases_functions_113_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT count(*) FROM pz.t1 HAVING false) IS NULL;

-- name: cases_functions_113_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT count(*) FROM pz.t1 HAVING false) IS NULL);

-- name: cases_functions_113_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT count(*) FROM pz.t1 HAVING false) IS NULL) IS NULL;

-- name: cases_functions_114_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT count(*) FROM (SELECT 1) s LIMIT 0) IS NULL;

-- name: cases_functions_114_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT count(*) FROM (SELECT 1) s LIMIT 0) IS NULL);

-- name: cases_functions_114_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT count(*) FROM (SELECT 1) s LIMIT 0) IS NULL) IS NULL;

-- name: cases_functions_115_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT count(*) FROM (SELECT 1) s GROUP BY ()) = 1;

-- name: cases_functions_115_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT count(*) FROM (SELECT 1) s GROUP BY ()) = 1);

-- name: cases_functions_115_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT count(*) FROM (SELECT 1) s GROUP BY ()) = 1) IS NULL;

-- name: cases_functions_116_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT fx.cnt(1) FROM pz.t1 WHERE false) IS NULL;

-- name: cases_functions_116_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT fx.cnt(1) FROM pz.t1 WHERE false) IS NULL);

-- name: cases_functions_116_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT fx.cnt(1) FROM pz.t1 WHERE false) IS NULL) IS NULL;

-- name: cases_functions_117_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT fx.last(x) FROM (SELECT NULL::int AS x) s) IS NULL;

-- name: cases_functions_117_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT fx.last(x) FROM (SELECT NULL::int AS x) s) IS NULL);

-- name: cases_functions_117_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT fx.last(x) FROM (SELECT NULL::int AS x) s) IS NULL) IS NULL;

-- name: cases_functions_118_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT string_agg(x, NULL) FROM (SELECT 'a' AS x) s) IS NULL;

-- name: cases_functions_118_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT string_agg(x, NULL) FROM (SELECT 'a' AS x) s) IS NULL);

-- name: cases_functions_118_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT string_agg(x, NULL) FROM (SELECT 'a' AS x) s) IS NULL) IS NULL;

-- name: cases_functions_119_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT string_agg(x, ',') FROM (SELECT NULL::text AS x) s) IS NULL;

-- name: cases_functions_119_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT string_agg(x, ',') FROM (SELECT NULL::text AS x) s) IS NULL);

-- name: cases_functions_119_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT string_agg(x, ',') FROM (SELECT NULL::text AS x) s) IS NULL) IS NULL;

-- name: cases_functions_120_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT percentile_cont(NULL::float8) WITHIN GROUP (ORDER BY x) FROM (SELECT 1.0::float8 AS x) s) IS NULL;

-- name: cases_functions_120_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT percentile_cont(NULL::float8) WITHIN GROUP (ORDER BY x) FROM (SELECT 1.0::float8 AS x) s) IS NULL);

-- name: cases_functions_120_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT percentile_cont(NULL::float8) WITHIN GROUP (ORDER BY x) FROM (SELECT 1.0::float8 AS x) s) IS NULL) IS NULL;

-- name: cases_functions_121_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY x) FROM (SELECT NULL::float8 AS x) s) IS NULL;

-- name: cases_functions_121_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY x) FROM (SELECT NULL::float8 AS x) s) IS NULL);

-- name: cases_functions_121_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY x) FROM (SELECT NULL::float8 AS x) s) IS NULL) IS NULL;

-- name: cases_functions_122_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT mode() WITHIN GROUP (ORDER BY x) FROM (SELECT 1 AS x) s) IS NULL;

-- name: cases_functions_122_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT mode() WITHIN GROUP (ORDER BY x) FROM (SELECT 1 AS x) s) IS NULL);

-- name: cases_functions_122_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT mode() WITHIN GROUP (ORDER BY x) FROM (SELECT 1 AS x) s) IS NULL) IS NULL;

-- name: cases_functions_123_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT rank(1) WITHIN GROUP (ORDER BY x) FROM (SELECT 1 AS x) s WHERE false) IS NULL;

-- name: cases_functions_123_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT rank(1) WITHIN GROUP (ORDER BY x) FROM (SELECT 1 AS x) s WHERE false) IS NULL);

-- name: cases_functions_123_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT rank(1) WITHIN GROUP (ORDER BY x) FROM (SELECT 1 AS x) s WHERE false) IS NULL) IS NULL;

-- name: cases_functions_124_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT count(*) FILTER (WHERE false) FROM (SELECT 1) s) = 0;

-- name: cases_functions_124_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT count(*) FILTER (WHERE false) FROM (SELECT 1) s) = 0);

-- name: cases_functions_124_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT count(*) FILTER (WHERE false) FROM (SELECT 1) s) = 0) IS NULL;

-- name: cases_functions_125_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT max(1) FILTER (WHERE false) FROM (SELECT 1) s) IS NULL;

-- name: cases_functions_125_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT max(1) FILTER (WHERE false) FROM (SELECT 1) s) IS NULL);

-- name: cases_functions_125_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT max(1) FILTER (WHERE false) FROM (SELECT 1) s) IS NULL) IS NULL;

-- name: cases_functions_126_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT array_agg(x) FROM (SELECT NULL::int AS x) s) IS NULL;

-- name: cases_functions_126_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT array_agg(x) FROM (SELECT NULL::int AS x) s) IS NULL);

-- name: cases_functions_126_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT array_agg(x) FROM (SELECT NULL::int AS x) s) IS NULL) IS NULL;

-- name: cases_functions_127_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT array_agg(x) FILTER (WHERE false) FROM (SELECT 1 AS x) s GROUP BY x) IS NULL;

-- name: cases_functions_127_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT array_agg(x) FILTER (WHERE false) FROM (SELECT 1 AS x) s GROUP BY x) IS NULL);

-- name: cases_functions_127_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT array_agg(x) FILTER (WHERE false) FROM (SELECT 1 AS x) s GROUP BY x) IS NULL) IS NULL;

-- name: cases_functions_128_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT array_agg(x) FROM (SELECT NULL::int AS x) s GROUP BY x) IS NULL;

-- name: cases_functions_128_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT array_agg(x) FROM (SELECT NULL::int AS x) s GROUP BY x) IS NULL);

-- name: cases_functions_128_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT array_agg(x) FROM (SELECT NULL::int AS x) s GROUP BY x) IS NULL) IS NULL;

-- name: cases_functions_129_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT max(x) FROM (SELECT NULL::int AS x) s GROUP BY x) IS NULL;

-- name: cases_functions_129_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT max(x) FROM (SELECT NULL::int AS x) s GROUP BY x) IS NULL);

-- name: cases_functions_129_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT max(x) FROM (SELECT NULL::int AS x) s GROUP BY x) IS NULL) IS NULL;

-- name: cases_functions_130_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT bool_and(x) FROM (SELECT NULL::bool AS x) s) IS NULL;

-- name: cases_functions_130_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT bool_and(x) FROM (SELECT NULL::bool AS x) s) IS NULL);

-- name: cases_functions_130_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT bool_and(x) FROM (SELECT NULL::bool AS x) s) IS NULL) IS NULL;

-- name: cases_functions_131_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT stddev(x) FROM (SELECT 1 AS x) s) IS NULL;

-- name: cases_functions_131_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT stddev(x) FROM (SELECT 1 AS x) s) IS NULL);

-- name: cases_functions_131_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT stddev(x) FROM (SELECT 1 AS x) s) IS NULL) IS NULL;

-- name: cases_functions_132_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT var_pop(x) FROM (SELECT 1 AS x) s) IS NULL;

-- name: cases_functions_132_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT var_pop(x) FROM (SELECT 1 AS x) s) IS NULL);

-- name: cases_functions_132_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT var_pop(x) FROM (SELECT 1 AS x) s) IS NULL) IS NULL;

-- name: cases_functions_133_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT corr(x, x) FROM (SELECT 1 AS x) s) IS NULL;

-- name: cases_functions_133_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT corr(x, x) FROM (SELECT 1 AS x) s) IS NULL);

-- name: cases_functions_133_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT corr(x, x) FROM (SELECT 1 AS x) s) IS NULL) IS NULL;

-- name: cases_functions_134_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT json_object_agg('k', x) FROM (SELECT NULL::int AS x) s) IS NULL;

-- name: cases_functions_134_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT json_object_agg('k', x) FROM (SELECT NULL::int AS x) s) IS NULL);

-- name: cases_functions_134_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT json_object_agg('k', x) FROM (SELECT NULL::int AS x) s) IS NULL) IS NULL;

-- name: cases_functions_135_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT jsonb_agg_strict(x) FROM (SELECT NULL::int AS x) s) IS NULL;

-- name: cases_functions_135_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT jsonb_agg_strict(x) FROM (SELECT NULL::int AS x) s) IS NULL);

-- name: cases_functions_135_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT jsonb_agg_strict(x) FROM (SELECT NULL::int AS x) s) IS NULL) IS NULL;

-- name: cases_functions_136_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT count(DISTINCT x) FROM (SELECT NULL::int AS x) s) = 0;

-- name: cases_functions_136_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT count(DISTINCT x) FROM (SELECT NULL::int AS x) s) = 0);

-- name: cases_functions_136_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT count(DISTINCT x) FROM (SELECT NULL::int AS x) s) = 0) IS NULL;

-- name: cases_functions_137_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT regr_count(x, x) FROM (SELECT NULL::int AS x) s) = 0;

-- name: cases_functions_137_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT regr_count(x, x) FROM (SELECT NULL::int AS x) s) = 0);

-- name: cases_functions_137_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT regr_count(x, x) FROM (SELECT NULL::int AS x) s) = 0) IS NULL;

-- name: cases_functions_138_true :many
-- expect: NN
SELECT 1 AS c WHERE EXISTS (SELECT count(*) FROM pz.t1 WHERE false);

-- name: cases_functions_138_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (EXISTS (SELECT count(*) FROM pz.t1 WHERE false));

-- name: cases_functions_138_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (EXISTS (SELECT count(*) FROM pz.t1 WHERE false)) IS NULL;

-- name: cases_functions_139_true :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT EXISTS (SELECT count(*) FROM pz.t1 WHERE false);

-- name: cases_functions_139_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (NOT EXISTS (SELECT count(*) FROM pz.t1 WHERE false));

-- name: cases_functions_139_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (NOT EXISTS (SELECT count(*) FROM pz.t1 WHERE false)) IS NULL;

-- name: cases_functions_140_true :many
-- expect: ⊥
SELECT 1 AS c WHERE EXISTS (SELECT count(*) FROM pz.t1 HAVING count(*) > 100);

-- name: cases_functions_140_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (EXISTS (SELECT count(*) FROM pz.t1 HAVING count(*) > 100));

-- name: cases_functions_140_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (EXISTS (SELECT count(*) FROM pz.t1 HAVING count(*) > 100)) IS NULL;

-- name: cases_functions_141_true :many
-- expect: ⊥
SELECT 1 AS c WHERE 1 IN (SELECT count(*) FROM pz.t1 WHERE false);

-- name: cases_functions_141_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (1 IN (SELECT count(*) FROM pz.t1 WHERE false));

-- name: cases_functions_141_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (1 IN (SELECT count(*) FROM pz.t1 WHERE false)) IS NULL;

-- name: cases_functions_142_true :many
-- expect: NN
SELECT 1 AS c WHERE 0 = (SELECT count(*) FROM pz.t1 WHERE false);

-- name: cases_functions_142_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (0 = (SELECT count(*) FROM pz.t1 WHERE false));

-- name: cases_functions_142_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (0 = (SELECT count(*) FROM pz.t1 WHERE false)) IS NULL;

-- name: cases_functions_143_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT count(*) FROM pz.t1) = (SELECT count(*) FROM pz.t1);

-- name: cases_functions_143_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT count(*) FROM pz.t1) = (SELECT count(*) FROM pz.t1));

-- name: cases_functions_143_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT count(*) FROM pz.t1) = (SELECT count(*) FROM pz.t1)) IS NULL;

-- name: cases_functions_144_true :many
-- expect: ⊥
SELECT 1 AS c WHERE EXISTS (SELECT 1 FROM unnest(NULL::int[]));

-- name: cases_functions_144_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (EXISTS (SELECT 1 FROM unnest(NULL::int[])));

-- name: cases_functions_144_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (EXISTS (SELECT 1 FROM unnest(NULL::int[]))) IS NULL;

-- name: cases_functions_145_true :many
-- expect: ⊥
SELECT 1 AS c WHERE EXISTS (SELECT 1 FROM unnest('{}'::int[]));

-- name: cases_functions_145_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (EXISTS (SELECT 1 FROM unnest('{}'::int[])));

-- name: cases_functions_145_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (EXISTS (SELECT 1 FROM unnest('{}'::int[]))) IS NULL;

-- name: cases_functions_146_true :many
-- expect: ⊥
SELECT 1 AS c WHERE EXISTS (SELECT 1 FROM generate_series(1, NULL::int));

-- name: cases_functions_146_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (EXISTS (SELECT 1 FROM generate_series(1, NULL::int)));

-- name: cases_functions_146_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (EXISTS (SELECT 1 FROM generate_series(1, NULL::int))) IS NULL;

-- name: cases_functions_147_true :many
-- expect: ⊥
SELECT 1 AS c WHERE EXISTS (SELECT 1 FROM generate_series(1, 0));

-- name: cases_functions_147_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (EXISTS (SELECT 1 FROM generate_series(1, 0)));

-- name: cases_functions_147_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (EXISTS (SELECT 1 FROM generate_series(1, 0))) IS NULL;

-- name: cases_functions_148_true :many
-- expect: ⊥
SELECT 1 AS c WHERE EXISTS (SELECT 1 FROM jsonb_each('{}'));

-- name: cases_functions_148_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (EXISTS (SELECT 1 FROM jsonb_each('{}')));

-- name: cases_functions_148_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (EXISTS (SELECT 1 FROM jsonb_each('{}'))) IS NULL;

-- name: cases_functions_149_true :many
-- expect: ⊥
SELECT 1 AS c WHERE EXISTS (SELECT unnest(NULL::int[]));

-- name: cases_functions_149_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (EXISTS (SELECT unnest(NULL::int[])));

-- name: cases_functions_149_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (EXISTS (SELECT unnest(NULL::int[]))) IS NULL;

-- name: cases_functions_150_true :many
-- expect: NN
SELECT 1 AS c WHERE EXISTS (SELECT 1 FROM lower(NULL) AS l);

-- name: cases_functions_150_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT (EXISTS (SELECT 1 FROM lower(NULL) AS l));

-- name: cases_functions_150_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (EXISTS (SELECT 1 FROM lower(NULL) AS l)) IS NULL;

-- name: cases_functions_151_true :many
-- expect: ⊥
SELECT 1 AS c WHERE EXISTS (SELECT 1 FROM fx.series(NULL));

-- name: cases_functions_151_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT (EXISTS (SELECT 1 FROM fx.series(NULL)));

-- name: cases_functions_151_null :many
-- expect: ⊥
SELECT 1 AS c WHERE (EXISTS (SELECT 1 FROM fx.series(NULL))) IS NULL;

-- name: cases_functions_152_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT unnest('{NULL}'::int[])) IS NULL;

-- name: cases_functions_152_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT unnest('{NULL}'::int[])) IS NULL);

-- name: cases_functions_152_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT unnest('{NULL}'::int[])) IS NULL) IS NULL;

-- name: cases_functions_153_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT x FROM jsonb_array_elements('[null]') AS x) IS NULL;

-- name: cases_functions_153_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT x FROM jsonb_array_elements('[null]') AS x) IS NULL);

-- name: cases_functions_153_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT x FROM jsonb_array_elements('[null]') AS x) IS NULL) IS NULL;

-- name: cases_functions_154_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT x FROM jsonb_array_elements_text('[null]') AS x) IS NULL;

-- name: cases_functions_154_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT x FROM jsonb_array_elements_text('[null]') AS x) IS NULL);

-- name: cases_functions_154_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT x FROM jsonb_array_elements_text('[null]') AS x) IS NULL) IS NULL;

-- name: cases_functions_155_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT k FROM jsonb_object_keys('{"a":1}') AS k) IS NULL;

-- name: cases_functions_155_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT k FROM jsonb_object_keys('{"a":1}') AS k) IS NULL);

-- name: cases_functions_155_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT k FROM jsonb_object_keys('{"a":1}') AS k) IS NULL) IS NULL;

-- name: cases_functions_156_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT e.value FROM jsonb_each('{"a":null}') AS e) IS NULL;

-- name: cases_functions_156_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT e.value FROM jsonb_each('{"a":null}') AS e) IS NULL);

-- name: cases_functions_156_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT e.value FROM jsonb_each('{"a":null}') AS e) IS NULL) IS NULL;

-- name: cases_functions_157_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT e.value FROM jsonb_each_text('{"a":null}') AS e) IS NULL;

-- name: cases_functions_157_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT e.value FROM jsonb_each_text('{"a":null}') AS e) IS NULL);

-- name: cases_functions_157_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT e.value FROM jsonb_each_text('{"a":null}') AS e) IS NULL) IS NULL;

-- name: cases_functions_158_true :many
-- expect: ⊥
SELECT 1 AS c WHERE (SELECT g FROM generate_series(1, 1) g) IS NULL;

-- name: cases_functions_158_false :many
-- expect: NN
SELECT 1 AS c WHERE NOT ((SELECT g FROM generate_series(1, 1) g) IS NULL);

-- name: cases_functions_158_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT g FROM generate_series(1, 1) g) IS NULL) IS NULL;

-- name: cases_functions_159_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT o FROM generate_series(5, 5) WITH ORDINALITY AS g(v, o)) = 1;

-- name: cases_functions_159_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT o FROM generate_series(5, 5) WITH ORDINALITY AS g(v, o)) = 1);

-- name: cases_functions_159_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT o FROM generate_series(5, 5) WITH ORDINALITY AS g(v, o)) = 1) IS NULL;

-- name: cases_functions_160_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT l FROM lower(NULL::text) AS l) IS NULL;

-- name: cases_functions_160_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT l FROM lower(NULL::text) AS l) IS NULL);

-- name: cases_functions_160_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT l FROM lower(NULL::text) AS l) IS NULL) IS NULL;

-- name: cases_functions_161_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT x FROM unnest('{1,NULL}'::int[]) WITH ORDINALITY AS u(x, n) WHERE n = 2) IS NULL;

-- name: cases_functions_161_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT x FROM unnest('{1,NULL}'::int[]) WITH ORDINALITY AS u(x, n) WHERE n = 2) IS NULL);

-- name: cases_functions_161_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT x FROM unnest('{1,NULL}'::int[]) WITH ORDINALITY AS u(x, n) WHERE n = 2) IS NULL) IS NULL;

-- name: cases_functions_162_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT y FROM unnest('{1}'::int[], '{a,b}'::text[]) AS u(x, y) WHERE x IS NULL) = 'b';

-- name: cases_functions_162_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT y FROM unnest('{1}'::int[], '{a,b}'::text[]) AS u(x, y) WHERE x IS NULL) = 'b');

-- name: cases_functions_162_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT y FROM unnest('{1}'::int[], '{a,b}'::text[]) AS u(x, y) WHERE x IS NULL) = 'b') IS NULL;

-- name: cases_functions_163_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT s FROM string_to_table('a,x', ',', 'x') AS s WHERE s IS NULL LIMIT 1) IS NULL;

-- name: cases_functions_163_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT s FROM string_to_table('a,x', ',', 'x') AS s WHERE s IS NULL LIMIT 1) IS NULL);

-- name: cases_functions_163_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT s FROM string_to_table('a,x', ',', 'x') AS s WHERE s IS NULL LIMIT 1) IS NULL) IS NULL;

-- name: cases_functions_164_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT p.v FROM fx.pairs(3) AS p WHERE p.k = 2) IS NULL;

-- name: cases_functions_164_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT p.v FROM fx.pairs(3) AS p WHERE p.k = 2) IS NULL);

-- name: cases_functions_164_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT p.v FROM fx.pairs(3) AS p WHERE p.k = 2) IS NULL) IS NULL;

-- name: cases_functions_165_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT u FROM unnest('{1}'::int[]) AS u, unnest('{2,3}'::int[]) AS w LIMIT 1) = 1;

-- name: cases_functions_165_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT u FROM unnest('{1}'::int[]) AS u, unnest('{2,3}'::int[]) AS w LIMIT 1) = 1);

-- name: cases_functions_165_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT u FROM unnest('{1}'::int[]) AS u, unnest('{2,3}'::int[]) AS w LIMIT 1) = 1) IS NULL;

-- name: cases_functions_167_true :many
-- expect: NN
SELECT 1 AS c WHERE (SELECT r.a FROM jsonb_to_recordset('[{"b":1}]') AS r(a int, b int)) IS NULL;

-- name: cases_functions_167_false :many
-- expect: ⊥
SELECT 1 AS c WHERE NOT ((SELECT r.a FROM jsonb_to_recordset('[{"b":1}]') AS r(a int, b int)) IS NULL);

-- name: cases_functions_167_null :many
-- expect: ⊥
SELECT 1 AS c WHERE ((SELECT r.a FROM jsonb_to_recordset('[{"b":1}]') AS r(a int, b int)) IS NULL) IS NULL;
