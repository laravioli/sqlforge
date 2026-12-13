-- casts to every kind of type

-- name: x_is_json_value :many
SELECT t.s IS JSON AS p FROM pz.t t;

-- name: x_is_json_filter :many
SELECT t.s FROM pz.t t WHERE t.s IS JSON;

-- name: x_is_not_json_filter :many
SELECT t.s FROM pz.t t WHERE t.s IS NOT JSON;

-- name: x_is_json_object :many
SELECT t.j FROM pz.t t WHERE t.j::text IS JSON OBJECT;

-- name: x_is_json_scalar_value :many
SELECT t.j::text IS JSON SCALAR AS p FROM pz.t t;

-- name: x_is_normalized :many
SELECT t.s FROM pz.t t WHERE t.s IS NORMALIZED;

-- name: x_is_normalized_value :many
SELECT t.s IS NOT NORMALIZED AS p FROM pz.t t;

-- name: x_overlaps_value :many
SELECT (t.d, t.d + 1) OVERLAPS (DATE '2000-01-01', DATE '2030-01-01') AS p FROM pz.t t;

-- name: x_overlaps_filter :many
SELECT t.d FROM pz.t t WHERE (t.d, t.d + 1) OVERLAPS (DATE '2000-01-01', DATE '2030-01-01');

-- name: x_starts_with_op :many
SELECT t.s FROM pz.t t WHERE t.s ^@ 'a';

-- name: x_like_any_null :many
SELECT t.s LIKE ANY (ARRAY['a%', NULL]) AS p FROM pz.t t;

-- name: x_like_any_filter :many
SELECT t.s FROM pz.t t WHERE t.s LIKE ANY (ARRAY['a%', 'b%']);

-- name: x_ilike_all_filter :many
SELECT t.s FROM pz.t t WHERE t.s ILIKE ALL (ARRAY['a%', '%']);

-- name: x_not_similar :many
SELECT t.s FROM pz.t t WHERE t.s NOT SIMILAR TO 'a%';

-- name: x_tsearch :many
SELECT t.s FROM pz.t t WHERE to_tsvector('simple', t.s) @@ to_tsquery('simple', 'a');

-- name: x_jsonpath_exists :many
SELECT t.j FROM pz.t t WHERE t.j @? '$.k';

-- name: x_jsonpath_match :many
SELECT t.j FROM pz.t t WHERE t.j @@ '$.k == 1';

-- name: x_jsonb_any_keys :many
SELECT t.j FROM pz.t t WHERE t.j ?| ARRAY['k', 'z'];

-- name: x_jsonb_all_keys_value :many
SELECT t.j ?& ARRAY['k'] AS p FROM pz.t t;

-- name: x_is_not_true :many
SELECT t.f FROM pz.t t WHERE t.f IS NOT TRUE;

-- name: x_is_not_false_value :many
SELECT t.f IS NOT FALSE AS p FROM pz.t t;

-- name: x_is_unknown :many
SELECT t.f FROM pz.t t WHERE t.f IS UNKNOWN;

-- name: x_is_not_unknown :many
SELECT t.f FROM pz.t t WHERE t.f IS NOT UNKNOWN;

-- name: x_cmp_is_unknown :many
SELECT t.a, t.b FROM pz.t t WHERE (t.a < t.b) IS UNKNOWN;

-- name: x_any_literal_array_null :many
SELECT t.a = ANY ('{1,NULL}'::int[]) AS p FROM pz.t t;

-- name: x_any_literal_array_filter :many
SELECT t.a FROM pz.t t WHERE t.a = ANY ('{1,2}'::int[]);

-- name: x_in_union_null :many
SELECT t.a IN (SELECT 1 UNION SELECT NULL::int) AS p FROM pz.t t;

-- name: x_notin_union_null :many
SELECT t.a FROM pz.t t WHERE t.a NOT IN (SELECT 1 UNION SELECT NULL::int);

-- name: x_row_in_sub :many
SELECT t.a, t.s FROM pz.t t WHERE (t.a, t.s) IN (SELECT u.a, u.s FROM pz.u u);

-- name: x_row_notin_sub_value :many
SELECT (t.a, t.s) NOT IN (SELECT u.a, u.s FROM pz.u u) AS p FROM pz.t t;

-- name: x_bool_eq_true :many
SELECT t.f FROM pz.t t WHERE t.f = true;

-- name: x_bool_neq_false_value :many
SELECT t.f <> false AS p FROM pz.t t;

-- name: x_arr_overlap_null :many
SELECT t.arr FROM pz.t t WHERE t.arr && ARRAY[NULL]::int[];

-- name: x_between_symmetric_null :many
SELECT t.a FROM pz.t t WHERE t.a BETWEEN SYMMETRIC NULL AND 1;

-- name: x_exists_correlated_null :many
SELECT t.a FROM pz.t t WHERE EXISTS (SELECT 1 WHERE t.a IS NULL);

-- name: x_not_exists_anti :many
SELECT t.a FROM pz.t t WHERE NOT EXISTS (SELECT 1 FROM pz.u u WHERE u.a = t.a);

-- name: x_case_null_when :many
SELECT t.f FROM pz.t t WHERE CASE WHEN NULL THEN true ELSE t.f END;

-- name: x_coalesce_three :many
SELECT t.f, t.a FROM pz.t t WHERE COALESCE(t.f, t.a > 0, NULL);

-- name: x_regex_null :many
SELECT t.s FROM pz.t t WHERE t.s ~ NULL;

-- name: x_all_empty_sub :many
SELECT t.a FROM pz.t t WHERE t.a > ALL (SELECT u.a FROM pz.u u WHERE false);

-- name: x_any_empty_array :many
SELECT t.a FROM pz.t t WHERE t.a = ANY (ARRAY[]::int[]);

-- name: x_not_not :many
SELECT t.a FROM pz.t t WHERE NOT NOT (t.a > 0);

-- name: x_is_true_and_false :many
SELECT t.f FROM pz.t t WHERE t.f IS TRUE AND t.f IS FALSE;

-- name: x_distinct_rows :many
SELECT t.a, t.s FROM pz.t t WHERE ROW(t.a, t.s) IS NOT DISTINCT FROM ROW(NULL::int, NULL::text);

-- name: x_comp_eq_literal :many
SELECT t.r FROM pz.t t WHERE t.r = '(,)'::pz.pr;

-- name: x_comp_lt_value :many
SELECT t.r < t.rn AS p FROM pz.t t;
