-- casts in predicates: what a cast tells about NULL

-- name: sc_int_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::int IS NULL;

-- name: sc_bigint_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::bigint IS NULL;

-- name: sc_numeric_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::numeric(10, 2) IS NULL;

-- name: sc_float8_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::float8 IS NULL;

-- name: sc_real_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::real IS NULL;

-- name: sc_smallint_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::smallint IS NULL;

-- name: sc_varchar_isnull :many
-- expect: NUL
SELECT t.s FROM pz.t t WHERE t.s::varchar(3) IS NULL;

-- name: sc_char_isnull :many
-- expect: NUL
SELECT t.s FROM pz.t t WHERE t.s::char(2) IS NULL;

-- name: sc_bpchar_isnull :many
-- expect: NUL
SELECT t.s FROM pz.t t WHERE t.s::bpchar IS NULL;

-- name: sc_name_isnull :many
-- expect: NUL
SELECT t.s FROM pz.t t WHERE t.s::name IS NULL;

-- name: sc_bool_int_isnull :many
-- expect: NUL
SELECT t.f FROM pz.t t WHERE t.f::int IS NULL;

-- name: sc_bool_text_isnull :many
-- expect: NUL
SELECT t.f FROM pz.t t WHERE t.f::text IS NULL;

-- name: sc_date_ts_isnull :many
-- expect: NUL
SELECT t.d FROM pz.t t WHERE t.d::timestamp IS NULL;

-- name: sc_date_tstz_isnull :many
-- expect: NUL
SELECT t.d FROM pz.t t WHERE t.d::timestamp with time zone IS NULL;

-- name: sc_numeric_int_isnull :many
-- expect: NUL
SELECT t.n FROM pz.t t WHERE t.n::int IS NULL;

-- name: sc_jsonb_text_isnull :many
-- expect: NUL
SELECT t.j FROM pz.t t WHERE t.j::text IS NULL;

-- name: sc_jsonb_json_isnull :many
-- expect: NUL
SELECT t.j FROM pz.t t WHERE t.j::json IS NULL;

-- name: sc_enum_text_isnull :many
-- expect: NUL
SELECT t.m FROM pz.t t WHERE t.m::text IS NULL;

-- name: sc_array_text_isnull :many
-- expect: NUL[⊥]
SELECT t.arr FROM pz.t t WHERE t.arr::text IS NULL;

-- name: sc_array_bigint_isnull :many
-- expect: NUL[⊥]
SELECT t.arr FROM pz.t t WHERE t.arr::bigint[] IS NULL;

-- name: sc_tarr_varchar_isnull :many
-- expect: NUL[⊥]
SELECT t.tarr FROM pz.t t WHERE t.tarr::varchar[] IS NULL;

-- name: sc_comp_text_isnull :many
-- expect: NUL
-- note: ROW(NULL, NULL)::text is '(,)': only a NULL r gives a NULL text
SELECT t.r FROM pz.t t WHERE t.r::text IS NULL;

-- name: sc_nncomp_text_isnull :many
-- expect: ⊥
-- note: rn is NOT NULL, and ROW(NULL, NULL)::text is '(,)'
SELECT t.rn FROM pz.t t WHERE t.rn::text IS NULL;

-- name: sc_oid_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::oid IS NULL;

-- name: sc_bit_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::bit(1) IS NULL;

-- name: sc_interval_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE (t.a || ' days')::interval IS NULL;

-- name: sc_cast_syntax_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE CAST(t.a AS character varying) IS NULL;

-- name: sc_quoted_text_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::"text" IS NULL;

-- name: sc_qualified_text_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::pg_catalog.text IS NULL;

-- name: sc_double_precision_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::double precision IS NULL;

-- name: sc_chain_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::text::varchar::text IS NULL;

-- name: sc_wholerow_text_isnull :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE t::text IS NULL;

-- name: sc_padded_row_text_isnull :many
-- expect: NUL
-- note: u::text is NULL only on the row the LEFT JOIN pads
SELECT u.id FROM pz.t t LEFT JOIN pz.u u ON u.a = t.a WHERE u::text IS NULL;

-- name: sc_padded_row_text_isnotnull :many
-- expect: NN
SELECT u.id FROM pz.t t LEFT JOIN pz.u u ON u.a = t.a WHERE u::text IS NOT NULL;

-- name: nn_int_isnotnull :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a::int IS NOT NULL;

-- name: nn_not_isnull :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE NOT (t.a::text IS NULL);

-- name: nn_not_isnotnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE NOT (t.a::text IS NOT NULL);

-- name: nn_distinct_null :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a::text IS DISTINCT FROM NULL;

-- name: nn_not_distinct_null :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::text IS NOT DISTINCT FROM NULL;

-- name: nn_isnull_value :many
-- expect: NN
SELECT t.a::int IS NULL AS p FROM pz.t t;

-- name: nn_isnull_and_isnotnull :many
-- expect: ⊥
SELECT t.a FROM pz.t t WHERE t.a::int IS NULL AND t.a::int IS NOT NULL;

-- name: nn_isnull_or_isnotnull :many
-- expect: ⊤
SELECT t.a FROM pz.t t WHERE t.a::text IS NULL OR t.a::text IS NOT NULL;

-- name: case_then_isnull :many
-- expect: NUL
SELECT CASE WHEN t.a::text IS NULL THEN t.a END AS v FROM pz.t t;

-- name: case_else_isnull :many
-- expect: NN
SELECT CASE WHEN t.a::text IS NULL THEN 0 ELSE t.a END AS v FROM pz.t t;

-- name: case_then_isnotnull :many
-- expect: NUL
SELECT CASE WHEN NOT (t.a::text IS NOT NULL) THEN t.a END AS v FROM pz.t t;

-- name: coalesce_cast :many
-- expect: NN
SELECT COALESCE(t.a::text, 'x') AS v FROM pz.t t;

-- name: outer_derived_isnull :many
-- expect: NUL
SELECT s.v FROM (SELECT t.a::text AS v FROM pz.t t) s WHERE s.v IS NULL;

-- name: outer_cte_isnull :many
-- expect: NUL
WITH c AS (SELECT t.a::int AS v FROM pz.t t) SELECT c.v FROM c WHERE c.v IS NULL;

-- name: outer_union_scalar_left :many
-- expect: NUL
SELECT x.v FROM (SELECT t.a::text AS v FROM pz.t t UNION ALL SELECT u.s FROM pz.u u) x WHERE x.v IS NULL;

-- name: outer_union_null_left :many
-- expect: NUL
SELECT x.v FROM (SELECT NULL AS v UNION ALL SELECT t.a::text FROM pz.t t) x WHERE x.v IS NULL;

-- name: outer_intersect_isnull :many
-- expect: NUL
SELECT x.v FROM (SELECT t.a::text AS v FROM pz.t t INTERSECT SELECT u.a::text FROM pz.u u) x WHERE x.v IS NULL;

-- name: outer_except_isnull :many
-- expect: NUL
SELECT x.v FROM (SELECT t.a::text AS v FROM pz.t t EXCEPT SELECT u.s FROM pz.u u) x WHERE x.v IS NULL;

-- name: outer_view_castrow_text :many
-- expect: ⊥
-- note: rp is a ROW constructor: never NULL, and its text never NULL
SELECT v.rp FROM pz.vt v WHERE v.rp::text IS NULL;

-- name: outer_lateral_isnull :many
-- expect: NUL
SELECT l.v FROM pz.t t, LATERAL (SELECT t.a::text AS v) l WHERE l.v IS NULL;

-- name: outer_nested_derived :many
-- expect: NUL
SELECT y.w FROM (SELECT x.v AS w FROM (SELECT t.s::varchar AS v FROM pz.t t) x) y WHERE y.w IS NULL;

-- name: outer_comp_cast_col :many
-- expect: NN
SELECT (s.v).x FROM (SELECT t.r::pz.pr AS v FROM pz.t t) s WHERE s.v IS NOT NULL;

-- name: comp_identity_isnull :many
-- expect: ⊤
-- note: IS NULL holds on NULL and on ROW(NULL, NULL), a value
SELECT t.r FROM pz.t t WHERE t.r::pz.pr IS NULL;

-- name: comp_identity_field :many
-- expect: NUL
SELECT (t.r).x FROM pz.t t WHERE t.r::pz.pr IS NULL;

-- name: comp_row_isnull :many
-- expect: NUL NUL
SELECT t.a, t.s FROM pz.t t WHERE ROW(t.a, t.s)::pz.pr IS NULL;

-- name: comp_row_isnotnull :many
-- expect: NN NN
SELECT t.a, t.s FROM pz.t t WHERE ROW(t.a, t.s)::pz.pr IS NOT NULL;

-- name: comp_row_domain_isnull :many
-- expect: NUL NUL
SELECT t.a, t.s FROM pz.t t WHERE ROW(t.a, t.s)::pz.dpr IS NULL;

-- name: comp_row_domain2_isnull :many
-- expect: NUL NUL
SELECT t.a, t.s FROM pz.t t WHERE ROW(t.a, t.s)::pz.dpr2 IS NULL;

-- name: comp_row_record_isnull :many
-- expect: NUL NUL
SELECT t.a, t.s FROM pz.t t WHERE ROW(t.a, t.s)::record IS NULL;

-- name: comp_row_quoted_isnull :many
-- expect: NUL NUL
SELECT t.a, t.s FROM pz.t t WHERE ROW(t.a, t.s)::"pz"."pr" IS NULL;

-- name: comp_row_upper_isnull :many
-- expect: NUL NUL
SELECT t.a, t.s FROM pz.t t WHERE ROW(t.a, t.s)::PZ.PR IS NULL;

-- name: comp_row_mixedcase_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE ROW(t.a)::pz."Pr2" IS NULL;

-- name: comp_nest_isnull :many
-- expect: NUL NUL
-- note: IS NULL is not recursive: the field t.r must be NULL itself
SELECT t.r, t.a FROM pz.t t WHERE ROW(t.r, t.a)::pz.nest IS NULL;

-- name: comp_nest_isnotnull :many
-- expect: NN
-- note: IS NOT NULL is not recursive: the field t.r must not be NULL itself
SELECT t.r FROM pz.t t WHERE ROW(t.r, 1)::pz.nest IS NOT NULL;

-- name: comp_empty_isnull :many
-- expect: NN
-- note: a row without fields IS NULL and IS NOT NULL at once
SELECT t.id FROM pz.t t WHERE ROW()::pz.empty IS NULL;

-- name: comp_empty_isnotnull :many
-- expect: NN
SELECT t.id FROM pz.t t WHERE ROW()::pz.empty IS NOT NULL;

-- name: comp_empty_both :many
-- expect: NN
-- note: a row without fields IS NULL and IS NOT NULL at once
SELECT t.id FROM pz.t t WHERE ROW()::pz.empty IS NULL AND ROW()::pz.empty IS NOT NULL;

-- name: comp_literal_field_isnull :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE ('(1,a)'::pz.pr).x IS NULL;

-- name: comp_null_isnotnull :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE NULL::pz.pr IS NOT NULL;

-- name: comp_null_field :many
-- expect: NUL
SELECT (NULL::pz.pr).x AS v FROM pz.t t;

-- name: comp_row_field :many
-- expect: ⊤
SELECT (ROW(t.a, t.s)::pz.pr).x AS v FROM pz.t t;

-- name: comp_row_nn_field :many
-- expect: NN
SELECT (ROW(t.c, t.s2)::pz.pr).x AS v FROM pz.t t;

-- name: comp_domain_field :many
-- expect: NN
SELECT (t.r::pz.dpr).y AS v FROM pz.t t WHERE t.r IS NOT NULL;

-- name: comp_isnull_and_isnotnull :many
-- expect: ⊥
SELECT t.r FROM pz.t t WHERE t.r::pz.pr IS NULL AND t.r::pz.pr IS NOT NULL;

-- name: comp_col_isnull_and_isnotnull :many
-- expect: ⊥
SELECT t.r FROM pz.t t WHERE t.r IS NULL AND t.r IS NOT NULL;

-- name: comp_text_to_comp :many
-- expect: NUL
-- note: ROW(NULL)::text is '()', read back as a row whose one field is NULL
SELECT t.a FROM pz.t t WHERE ROW(t.a)::text::pz."Pr2" IS NULL;

-- name: in_castrow_comp :many
-- expect: ⊤
-- note: IN compares the two ROWs field by field: NULL when a field is
SELECT ROW(t.a, t.s)::pz.pr IN (ROW(t.a, t.s)) AS p FROM pz.t t;

-- name: in_castrow_comp_filter :many
-- expect: NN NN
SELECT t.a, t.s FROM pz.t t WHERE ROW(t.a, t.s)::pz.pr IN (ROW(t.a, t.s));

-- name: in_castrow_text :many
-- expect: NN
SELECT ROW(t.a, t.s)::text IN (ROW(t.a, t.s)::text) AS p FROM pz.t t;

-- name: in_castrow_domain :many
-- expect: NN
-- note: a cast to a domain is no ROW: IN uses = on pz.dpr, record_eq, where NULL fields are equal
SELECT ROW(t.a, t.s)::pz.dpr IN (ROW(t.a, t.s)::pz.dpr) AS p FROM pz.t t;

-- name: in_castrow_record :many
-- expect: ⊤
-- note: both sides are ROWs: IN compares field by field
SELECT ROW(t.a, t.s)::record IN (ROW(t.a, t.s)) AS p FROM pz.t t;

-- name: in_col_castrow_right :many
-- expect: NN
-- note: t.r is no ROW: IN uses record_eq, where NULL fields are equal
SELECT t.r IN (ROW(t.a, t.s)::pz.pr) AS p FROM pz.t t WHERE t.r IS NOT NULL;

-- name: in_row_castrow_right :many
-- expect: ⊤
-- note: both sides are ROWs: IN compares field by field
SELECT ROW(t.a, t.s) IN (ROW(t.a, t.s)::pz.pr) AS p FROM pz.t t;

-- name: any_castrow_sub :many
-- expect: ⊤
-- note: the ROW on the left is compared field by field with the subquery's columns
SELECT ROW(t.a, t.s)::pz.pr = ANY (SELECT u.a, u.s FROM pz.u u) AS p FROM pz.t t;

-- name: any_castrow_domain_sub :many
-- expect: NN
-- note: record_eq on two values that are not NULL
SELECT ROW(t.a, t.s)::pz.dpr = ANY (SELECT u.r::pz.dpr FROM pz.u u WHERE u.r IS NOT NULL) AS p FROM pz.t t;

-- name: any_castrow_text_sub :many
-- expect: NN
SELECT ROW(t.a, t.s)::text = ANY (SELECT u.s FROM pz.u u WHERE u.s IS NOT NULL) AS p FROM pz.t t;

-- name: any_castrow_array :many
-- expect: NN
-- note: record_eq, where NULL fields are equal
SELECT ROW(t.a, t.s)::pz.pr = ANY (ARRAY[ROW(t.a, t.s)::pz.pr]) AS p FROM pz.t t;

-- name: any_cast_sub :many
-- expect: ⊤
SELECT t.a::text = ANY (SELECT u.s FROM pz.u u) AS p FROM pz.t t;

-- name: in_cast_list :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a::text IN ('1', '2');

-- name: notin_cast_list :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a::text NOT IN ('1');

-- name: eq_castrow_text :many
-- expect: NN
SELECT ROW(t.a, t.s)::text = ROW(t.a, t.s)::text AS p FROM pz.t t;

-- name: eq_castrow_comp :many
-- expect: NN
-- note: two casts, no ROW: = is record_eq, where NULL fields are equal
SELECT ROW(t.a, t.s)::pz.pr = ROW(t.a, t.s)::pz.pr AS p FROM pz.t t;

-- name: distinct_castrow_comp :many
-- expect: NN
SELECT ROW(t.a, t.s)::pz.pr IS DISTINCT FROM ROW(t.a, t.s)::pz.pr AS p FROM pz.t t;

-- name: arr_cast_isnull :many
-- expect: NUL[⊥]
SELECT t.arr FROM pz.t t WHERE t.arr::int[] IS NULL;

-- name: arr_ctor_cast_isnull :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE ARRAY[t.a]::text[] IS NULL;

-- name: arr_empty_cast_isnull :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE '{}'::int[] IS NULL;

-- name: arr_comp_cast_isnull :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE ARRAY[t.r]::pz.pr[] IS NULL;

-- name: unknown_null_isnull :many
-- expect: NN
SELECT NULL::unknown IS NULL AS p FROM pz.t t;

-- name: unknown_lit_isnull :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE 'x'::unknown IS NULL;

-- name: dom_posint_isnull :many
-- expect: ⊥
-- note: t.c + 1 is never NULL: the cast gives a value or fails
SELECT t.id FROM pz.t t WHERE (t.c + 1)::pz.posint IS NULL;

-- name: dom_posint_identity :many
-- expect: NUL
SELECT t.p FROM pz.t t WHERE t.p::pz.posint IS NULL;

-- name: dom_posint_to_int :many
-- expect: NUL
SELECT t.p FROM pz.t t WHERE t.p::int IS NULL;

-- name: enum_identity_isnull :many
-- expect: NUL
SELECT t.m FROM pz.t t WHERE t.m::pz.mood IS NULL;

-- name: enum_literal_isnull :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE 'ok'::pz.mood IS NULL;

-- name: dom_nn_case :many
-- expect: ⊤
-- note: the CASE without ELSE gives NULL, not checked against the NOT NULL domain
SELECT CASE WHEN t.a IS NOT NULL THEN t.a::pz.nnint END AS v FROM pz.t t;

-- name: param_cast_isnull_value :many
-- expect: NN
SELECT :p1::int IS NULL AS v FROM pz.t t;

-- name: param_cast_optional_filter :many
-- expect: ⊤
SELECT t.a FROM pz.t t WHERE (:p1::int IS NULL OR t.a = :p1::int);

-- name: sub_cast_value :many
-- expect: ⊤
SELECT (SELECT max(u.a) FROM pz.u u)::text AS v FROM pz.t t;

-- name: sub_count_cast_isnull :many
-- expect: ⊥
SELECT x.v FROM (SELECT (SELECT count(*) FROM pz.u u)::int AS v FROM pz.t t) x WHERE x.v IS NULL;

-- name: arith_cast_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE (t.a + 1)::text IS NULL;

-- name: neg_cast_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE (-t.a)::text IS NULL;

-- name: bool_cast_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE (t.a > 0)::int IS NULL;

-- name: case_cast_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.f AND (CASE WHEN t.f THEN t.a END)::text IS NULL;

-- name: coalesce_cast_isnull :many
-- expect: NUL NUL
SELECT t.a, t.b FROM pz.t t WHERE COALESCE(t.a, t.b)::text IS NULL;

-- name: nullif_cast_isnull :many
-- expect: ⊤
SELECT t.a FROM pz.t t WHERE NULLIF(t.a, 0)::text IS NULL;

-- name: func_cast_isnull :many
-- expect: NUL
SELECT t.s FROM pz.t t WHERE upper(t.s)::text IS NULL;

-- name: concat_cast_isnull :many
-- expect: NUL
SELECT t.s FROM pz.t t WHERE (t.s || 'x')::text IS NULL;

-- name: dot_cast_isnull :many
-- expect: NUL
SELECT (t.r).x FROM pz.t t WHERE (t.r).x::text IS NULL;

-- name: subscript_cast_isnull :many
-- expect: NUL
SELECT t.arr[1] AS v FROM pz.t t WHERE t.arr[1]::text IS NULL;

-- name: json_cast_isnull :many
-- expect: ⊤
SELECT t.j FROM pz.t t WHERE (t.j -> 'k')::text IS NULL;

-- name: cmp_cast_self :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a::text = t.a::text;

-- name: cmp_cast_lt :many
-- expect: NN NN
SELECT t.a, t.b FROM pz.t t WHERE t.a::text < t.b::text;

-- name: union_null_comp_isnull :many
-- expect: ⊤
SELECT x.c FROM (SELECT NULL AS c UNION ALL SELECT ROW(t.a, t.s)::pz.pr FROM pz.t t) x WHERE x.c IS NULL;

-- name: union_null_comp_value :many
-- expect: NN ⊤
SELECT x.c IS NULL AS p, x.c FROM (SELECT NULL AS c UNION ALL SELECT ROW(t.a, t.s)::pz.pr FROM pz.t t) x;

-- name: union_lit_comp_isnull :many
-- expect: NN
-- note: '(,)' is ROW(NULL, NULL), a value; the ROWs are never NULL
SELECT x.c FROM (SELECT '(,)' AS c UNION ALL SELECT ROW(t.a, t.s)::pz.pr FROM pz.t t) x WHERE x.c IS NULL;

-- name: union_comp_lit_isnull :many
-- expect: NN
-- note: '(,)' is ROW(NULL, NULL), a value; the ROWs are never NULL
SELECT x.c FROM (SELECT ROW(t.a, t.s)::pz.pr AS c FROM pz.t t UNION ALL SELECT '(,)') x WHERE x.c IS NULL;

-- name: case_lit_comp_isnull :many
-- expect: NN
-- note: with t.a not NULL, only the '(,)' branch IS NULL: t.f is true
SELECT t.f FROM pz.t t WHERE t.a IS NOT NULL AND (CASE WHEN t.f THEN '(,)' ELSE ROW(t.a, t.s)::pz.pr END) IS NULL;

-- name: coalesce_null_comp :many
-- expect: NN
SELECT COALESCE(NULL, ROW(t.a, t.s)::pz.pr) IS NULL AS p FROM pz.t t;

-- name: values_null_comp :many
-- expect: NUL
SELECT v.c FROM (VALUES (NULL), (ROW(1, NULL::text)::pz.pr)) AS v(c) WHERE v.c IS NULL;

-- name: values_lit_comp :many
-- expect: NN
SELECT v.c FROM (VALUES ('(,)'), (ROW(1, NULL::text)::pz.pr)) AS v(c) WHERE v.c IS NULL;

-- name: join_on_cast :many
-- expect: NN
SELECT u.a FROM pz.t t LEFT JOIN pz.u u ON u.a::text = t.a::text WHERE u.id IS NOT NULL;

-- name: join_on_cast_unmatched :many
-- expect: NUL
SELECT u.id FROM pz.t t LEFT JOIN pz.u u ON u.a::text = t.a::text WHERE u.id IS NULL;

-- name: agg_max_cast :many
-- expect: NUL
SELECT max(t.a::text) AS v FROM pz.t t WHERE t.a::text IS NULL;

-- name: group_having_cast :many
-- expect: NUL NN
SELECT t.a::text AS k, count(*) AS n FROM pz.t t GROUP BY t.a::text HAVING t.a::text IS NULL;

-- name: exists_cast :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE EXISTS (SELECT 1 FROM pz.u u WHERE u.a::text = t.a::text);

-- name: between_cast :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a::numeric BETWEEN 0 AND 1;

-- name: like_cast :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a::varchar LIKE '%';
