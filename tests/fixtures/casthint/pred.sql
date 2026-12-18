-- every predicate form on every shape of value

-- name: isnull_col :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a IS NULL;

-- name: isnotnull_col :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a IS NOT NULL;

-- name: isnull_nn_col :many
-- expect: ⊥
SELECT t.c FROM pz.t t WHERE t.c IS NULL;

-- name: isnull_out :many
-- expect: NN NN
SELECT t.a IS NULL AS p, t.c IS NULL AS q FROM pz.t t;

-- name: isnull_array :many
-- expect: NUL[⊥]
SELECT t.arr FROM pz.t t WHERE t.arr IS NULL;

-- name: isnotnull_array :many
-- expect: NN[⊤]
SELECT t.arr FROM pz.t t WHERE t.arr IS NOT NULL;

-- name: isnotnull_array_elem :many
-- expect: ⊤
SELECT t.arr[1] AS e FROM pz.t t WHERE t.arr IS NOT NULL;

-- name: isnull_comp :many
-- expect: ⊤
-- note: r IS NULL holds on NULL and on ROW(NULL, NULL), a value
SELECT t.r FROM pz.t t WHERE t.r IS NULL;

-- name: isnull_comp_field :many
-- expect: NUL
SELECT (t.r).x FROM pz.t t WHERE t.r IS NULL;

-- name: isnotnull_comp_field :many
-- expect: NN
SELECT (t.r).x FROM pz.t t WHERE t.r IS NOT NULL;

-- name: isnull_nn_comp :many
-- expect: NN
-- note: rn is NOT NULL: rn IS NULL keeps ROW(NULL, NULL), a value
SELECT t.rn FROM pz.t t WHERE t.rn IS NULL;

-- name: isnull_nn_comp_field :many
-- expect: NUL
SELECT (t.rn).x FROM pz.t t WHERE t.rn IS NULL;

-- name: isnull_row :many
-- expect: NUL NUL
SELECT t.a, t.b FROM pz.t t WHERE ROW(t.a, t.b) IS NULL;

-- name: isnotnull_row :many
-- expect: NN NN
SELECT t.a, t.b FROM pz.t t WHERE ROW(t.a, t.b) IS NOT NULL;

-- name: not_isnull_row :many
-- expect: ⊤ ⊤
SELECT t.a, t.b FROM pz.t t WHERE NOT (ROW(t.a, t.b) IS NULL);

-- name: not_isnotnull_row :many
-- expect: ⊤ ⊤
SELECT t.a, t.b FROM pz.t t WHERE NOT (ROW(t.a, t.b) IS NOT NULL);

-- name: isnull_row1 :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE ROW(t.a) IS NULL;

-- name: isnull_row_nested :many
-- expect: ⊥
-- note: IS NULL looks at ROW(ROW(t.a))'s one field, ROW(t.a), which is never NULL
SELECT t.a FROM pz.t t WHERE ROW(ROW(t.a)) IS NULL;

-- name: isnull_row_of_comp :many
-- expect: NUL
-- note: ROW(t.r) IS NULL: its one field t.r is NULL (ROW(NULL, NULL) is a value)
SELECT t.r FROM pz.t t WHERE ROW(t.r) IS NULL;

-- name: isnull_wholerow :many
-- expect: ⊥
-- note: t IS NULL needs every field NULL, and t.id is NOT NULL
SELECT t.id FROM pz.t t WHERE t IS NULL;

-- name: isnotnull_wholerow :many
-- expect: NN NN
SELECT t.a, t.r FROM pz.t t WHERE t IS NOT NULL;

-- name: isnull_wholerow_padded :many
-- expect: NUL
SELECT u.a FROM pz.t t LEFT JOIN pz.u u ON u.a = t.a WHERE u IS NULL;

-- name: isnull_jsonb :many
-- expect: NUL
SELECT t.j FROM pz.t t WHERE t.j IS NULL;

-- name: isnotnull_jsonb_key :many
-- expect: ⊤
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, j) VALUES (1, 1, 'x', true, ROW(1, 'a'), '{"k": 1}')
SELECT t.j ->> 'k' AS k FROM pz.t t WHERE t.j IS NOT NULL;

-- name: isnotnull_enum :many
-- expect: NN
SELECT t.m FROM pz.t t WHERE t.m IS NOT NULL;

-- name: isnull_domain :many
-- expect: NUL
SELECT t.p FROM pz.t t WHERE t.p IS NULL;

-- name: isnotnull_date :many
-- expect: NN
SELECT t.d FROM pz.t t WHERE t.d IS NOT NULL;

-- name: isnull_view_calc :many
-- expect: NUL
SELECT v.a1 FROM pz.vt v WHERE v.a1 IS NULL;

-- name: isnull_view_castrow :many
-- expect: NN
-- note: rp is a ROW constructor: never NULL, IS NULL when both fields are
SELECT v.rp FROM pz.vt v WHERE v.rp IS NULL;

-- name: isnotnull_view_castrow_field :many
-- expect: NN
SELECT (v.rp).x FROM pz.vt v WHERE v.rp IS NOT NULL;

-- name: isnull_view_concat :many
-- expect: NUL
SELECT v.sx FROM pz.vt v WHERE v.sx IS NULL;

-- name: isnotnull_view_bool :many
-- expect: NN
SELECT v.gt FROM pz.vt v WHERE v.gt IS NOT NULL;

-- name: isnull_constants :many
-- expect: NN NN NN
SELECT NULL IS NULL AS p, 1 IS NULL AS q, '' IS NULL AS r;

-- name: isnotnull_null_typed :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE NULL::int IS NOT NULL;

-- name: isnull_param :many
-- expect: NN
SELECT t.id FROM pz.t t WHERE :p1::int IS NULL;

-- name: isnull_scalar_subquery :many
-- expect: NN
SELECT t.id FROM pz.t t WHERE (SELECT u.a FROM pz.u u WHERE u.id = t.id + 100) IS NULL;

-- name: isnull_scalar_subquery_out :many
-- expect: NN
SELECT (SELECT max(u.a) FROM pz.u u) IS NULL AS p;

-- name: isnull_case :many
-- expect: ⊤
SELECT t.a FROM pz.t t WHERE CASE WHEN t.f THEN t.a END IS NULL;

-- name: isnull_coalesce :many
-- expect: NUL NUL
SELECT t.a, t.b FROM pz.t t WHERE COALESCE(t.a, t.b) IS NULL;

-- name: isnull_nullif :many
-- expect: ⊤
SELECT t.a FROM pz.t t WHERE NULLIF(t.a, 0) IS NULL;

-- name: isnotnull_nullif :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE NULLIF(t.a, 0) IS NOT NULL;

-- name: isnotnull_add :many
-- expect: NN NN
SELECT t.a, t.b FROM pz.t t WHERE (t.a + t.b) IS NOT NULL;

-- name: isnull_add :many
-- expect: ⊤
SELECT t.a FROM pz.t t WHERE (t.a + t.b) IS NULL;

-- name: isnotnull_mul0 :many
-- expect: NN ⊤
SELECT t.a, t.b FROM pz.t t WHERE (t.a * 0) IS NOT NULL;

-- name: isnull_cast_text :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::text IS NULL;

-- name: isnotnull_cast_text :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a::text IS NOT NULL;

-- name: isnull_cast_row :many
-- expect: NUL NUL
SELECT t.a, t.s FROM pz.t t WHERE ROW(t.a, t.s)::pz.pr IS NULL;

-- name: isnull_comp_text :many
-- expect: NUL
-- note: ROW(NULL, NULL)::text is '(,)': only a NULL r gives a NULL text
SELECT t.r FROM pz.t t WHERE t.r::text IS NULL;

-- name: isnotnull_comp_text :many
-- expect: NN
SELECT t.r FROM pz.t t WHERE t.r::text IS NOT NULL;

-- name: isnotnull_cast_domain_comp :many
-- expect: NN
-- note: IS NOT NULL on a domain over a composite tests each field
SELECT (t.r).y FROM pz.t t WHERE t.r::pz.dpr IS NOT NULL;

-- name: isnotnull_subscript :many
-- expect: NN[⊤]
SELECT t.arr FROM pz.t t WHERE t.arr[1] IS NOT NULL;

-- name: isnotnull_upper :many
-- expect: NN
SELECT t.s FROM pz.t t WHERE upper(t.s) IS NOT NULL;

-- name: isnotnull_concat :many
-- expect: NN
SELECT t.s FROM pz.t t WHERE (t.s || '') IS NOT NULL;

-- name: istrue_col :many
-- expect: NN
SELECT t.f FROM pz.t t WHERE t.f IS TRUE;

-- name: isnottrue_col :many
-- expect: ⊤
SELECT t.f FROM pz.t t WHERE t.f IS NOT TRUE;

-- name: isfalse_col :many
-- expect: NN
SELECT t.f FROM pz.t t WHERE t.f IS FALSE;

-- name: isnotfalse_col :many
-- expect: ⊤
SELECT t.f FROM pz.t t WHERE t.f IS NOT FALSE;

-- name: istrue_cmp :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE (t.a > 0) IS TRUE;

-- name: isnotfalse_cmp :many
-- expect: ⊤
SELECT t.a FROM pz.t t WHERE (t.a > 0) IS NOT FALSE;

-- name: istrue_out :many
-- expect: NN NN
SELECT t.f IS TRUE AS p, (t.a > 0) IS NOT TRUE AS q FROM pz.t t;

-- name: isnull_bool_cmp :many
-- expect: ⊤ ⊤
SELECT t.a, t.b FROM pz.t t WHERE (t.a = t.b) IS NULL;

-- name: cmp_eq_const :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a = 1;

-- name: cmp_neq_self :many
-- expect: ⊥
SELECT t.a FROM pz.t t WHERE t.a <> t.a;

-- name: cmp_eq_self :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a = t.a;

-- name: cmp_eq_null :many
-- expect: ⊥
SELECT t.a FROM pz.t t WHERE t.a = NULL;

-- name: cmp_eq_null_out :many
-- expect: NUL
SELECT t.a = NULL AS p FROM pz.t t;

-- name: cmp_lt_cols :many
-- expect: NN NN
SELECT t.a, t.b FROM pz.t t WHERE t.a < t.b;

-- name: cmp_text :many
-- expect: NN
SELECT t.s FROM pz.t t WHERE t.s >= 'a';

-- name: cmp_bool :many
-- expect: NN
SELECT t.f FROM pz.t t WHERE t.f = t.g;

-- name: cmp_array_nullelem :many
-- expect: NN[NUL]
-- note: array equality takes two NULL elements as equal: t.arr is {NULL}
SELECT t.arr FROM pz.t t WHERE t.arr = ARRAY[NULL]::int[];

-- name: cmp_array_self_out :many
-- expect: ⊤
SELECT t.arr = t.arr AS p FROM pz.t t;

-- name: cmp_comp_self :many
-- expect: NN
-- note: = on a composite (record_eq) takes NULL fields as equal: true on any non-NULL r
SELECT t.r FROM pz.t t WHERE t.r = t.r;

-- name: cmp_comp_out :many
-- expect: ⊤
SELECT t.r = t.rn AS p FROM pz.t t;

-- name: cmp_comp_cols :many
-- expect: NN
SELECT t.r FROM pz.t t WHERE t.r = t.rn;

-- name: cmp_row_self :many
-- expect: NN NN
-- note: ROW = ROW compares field by field, as a = a AND s = s
SELECT t.a, t.s FROM pz.t t WHERE ROW(t.a, t.s) = ROW(t.a, t.s);

-- name: cmp_row_vs_comp :many
-- expect: ⊤
-- note: ROW(t.a, t.s) = t.r is record_eq, where NULL fields are equal
SELECT t.a FROM pz.t t WHERE ROW(t.a, t.s) = t.r;

-- name: cmp_row_lt_a :many
-- expect: NN
-- note: the row comparison decides on t.a first: NULL when t.a is
SELECT t.a FROM pz.t t WHERE ROW(t.a, t.s) < ROW(1, 'z');

-- name: cmp_row_lt_s :many
-- expect: ⊤
-- note: t.a < 1 decides without t.s
SELECT t.s FROM pz.t t WHERE ROW(t.a, t.s) < ROW(1, 'z');

-- name: cmp_row_le_self_first :many
-- expect: NN
-- note: t.a equals itself: t.s <= 'z' decides
SELECT t.s FROM pz.t t WHERE ROW(t.a, t.s) <= ROW(t.a, 'z');

-- name: cmp_enum :many
-- expect: NN
SELECT t.m FROM pz.t t WHERE t.m > 'sad';

-- name: cmp_date :many
-- expect: NN
SELECT t.d FROM pz.t t WHERE t.d < CURRENT_DATE;

-- name: cmp_numeric :many
-- expect: NN
SELECT t.n FROM pz.t t WHERE t.n = 1.5;

-- name: cmp_jsonb_null :many
-- expect: NN
-- note: the JSON null is a value
SELECT t.j FROM pz.t t WHERE t.j = 'null'::jsonb;

-- name: cmp_neg :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE -t.a = t.a;

-- name: cmp_cast_self :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a::text = t.a::text;

-- name: cmp_cast_neq :many
-- expect: ⊥
SELECT t.a FROM pz.t t WHERE t.a::bigint <> t.a;

-- name: distinct_null :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a IS DISTINCT FROM NULL;

-- name: notdistinct_null :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a IS NOT DISTINCT FROM NULL;

-- name: notdistinct_cols :many
-- expect: ⊤ ⊤
SELECT t.a, t.b FROM pz.t t WHERE t.a IS NOT DISTINCT FROM t.b;

-- name: distinct_self :many
-- expect: ⊥
SELECT t.a FROM pz.t t WHERE t.a IS DISTINCT FROM t.a;

-- name: distinct_out :many
-- expect: NN
SELECT t.a IS DISTINCT FROM t.b AS p FROM pz.t t;

-- name: distinct_row :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE ROW(t.a, 1) IS DISTINCT FROM ROW(NULL::int, 1);

-- name: notdistinct_comp :many
-- expect: NN
SELECT t.r FROM pz.t t WHERE t.r IS NOT DISTINCT FROM t.rn;

-- name: distinct_comp_null :many
-- expect: NN
SELECT t.r FROM pz.t t WHERE t.r IS DISTINCT FROM NULL;

-- name: notdistinct_array :many
-- expect: NN[NUL]
SELECT t.arr FROM pz.t t WHERE t.arr IS NOT DISTINCT FROM '{NULL}';

-- name: in_list :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a IN (1, 2);

-- name: in_list_null :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a IN (1, NULL);

-- name: in_list_null_out :many
-- expect: ⊤
SELECT t.a IN (1, NULL) AS p FROM pz.t t;

-- name: notin_list_null :many
-- expect: ⊥
SELECT t.a FROM pz.t t WHERE t.a NOT IN (1, NULL);

-- name: notin_list :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a NOT IN (1, 2);

-- name: in_list_col :many
-- expect: NN NN
SELECT t.a, t.b FROM pz.t t WHERE t.a IN (t.b);

-- name: in_rows :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE ROW(t.a, t.s) IN (ROW(1, 'a'), ROW(2, 'b'));

-- name: in_rows_self :many
-- expect: NN
SELECT t.s FROM pz.t t WHERE ROW(t.a, t.s) IN (ROW(t.a, t.s));

-- name: in_castrow :many
-- expect: NN
-- note: ROW(...)::pz.pr is a ROW constructor of type pr: IN compares field by field
SELECT t.a FROM pz.t t WHERE ROW(t.a, t.s)::pz.pr IN (ROW(t.a, t.s));

-- name: in_comp :many
-- expect: NN
SELECT t.r FROM pz.t t WHERE t.r IN (t.rn);

-- name: in_sub :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a IN (SELECT u.a FROM pz.u u);

-- name: notin_sub :many
-- expect: ⊤
-- note: NOT IN an empty subquery is true, t.a NULL too
SELECT t.a FROM pz.t t WHERE t.a NOT IN (SELECT u.a FROM pz.u u);

-- name: notin_sub_nn :many
-- expect: ⊤
-- note: NOT IN an empty subquery is true, t.a NULL too
SELECT t.a FROM pz.t t WHERE t.a NOT IN (SELECT u.a FROM pz.u u WHERE u.a IS NOT NULL);

-- name: notin_sub_out :many
-- expect: ⊤
SELECT t.a NOT IN (SELECT u.a FROM pz.u u) AS p FROM pz.t t;

-- name: in_sub_rows_a :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE ROW(t.a, t.s) IN (SELECT u.a, u.s FROM pz.u u);

-- name: in_sub_rows_s :many
-- expect: NN
SELECT t.s FROM pz.t t WHERE ROW(t.a, t.s) IN (SELECT u.a, u.s FROM pz.u u);

-- name: in_sub_correlated :many
-- expect: NN
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, a) VALUES (1, 1, 'x', true, ROW(1, 'a'), 5); INSERT INTO pz.u (id, a) VALUES (101, 5)
SELECT t.a FROM pz.t t WHERE t.a IN (SELECT u.a FROM pz.u u WHERE u.id = t.id + 100);

-- name: any_array :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a = ANY (ARRAY[1, 2]);

-- name: any_array_null :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a = ANY (ARRAY[1, NULL]);

-- name: all_array_null :many
-- expect: ⊥
SELECT t.a FROM pz.t t WHERE t.a <> ALL (ARRAY[1, NULL]);

-- name: any_array_col :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a = ANY (t.arr);

-- name: all_array_col :many
-- expect: ⊤
-- note: <> ALL of an empty array is true, t.a NULL too
SELECT t.a FROM pz.t t WHERE t.a <> ALL (t.arr);

-- name: all_array_col_arr :many
-- expect: NN[NN]
-- note: a NULL element makes <> ALL NULL or false, never true
SELECT t.arr FROM pz.t t WHERE t.a <> ALL (t.arr);

-- name: any_array_col_out :many
-- expect: ⊤
SELECT t.a = ANY (t.arr) AS p FROM pz.t t;

-- name: any_sub :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a = ANY (SELECT u.a FROM pz.u u);

-- name: all_sub :many
-- expect: ⊤
-- note: > ALL of an empty subquery is true, t.a NULL too
SELECT t.a FROM pz.t t WHERE t.a > ALL (SELECT u.a FROM pz.u u);

-- name: any_empty_array :many
-- expect: ⊥
SELECT t.a FROM pz.t t WHERE t.a < ANY ('{}'::int[]);

-- name: all_empty_array :many
-- expect: ⊤
SELECT t.a FROM pz.t t WHERE t.a < ALL ('{}'::int[]);

-- name: any_sub_rows :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE ROW(t.a, t.s) = ANY (SELECT u.a, u.s FROM pz.u u);

-- name: any_comp_array :many
-- expect: NN
SELECT t.r FROM pz.t t WHERE t.r = ANY (ARRAY[t.rn]);

-- name: between :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a BETWEEN 0 AND 1;

-- name: between_null :many
-- expect: ⊥
SELECT t.a FROM pz.t t WHERE t.a BETWEEN NULL AND 1;

-- name: notbetween_null :many
-- expect: NN
-- note: NOT (t.a >= NULL AND t.a <= 1) is true when t.a > 1 only
SELECT t.a FROM pz.t t WHERE t.a NOT BETWEEN NULL AND 1;

-- name: between_symmetric :many
-- expect: NN NN
SELECT t.a, t.b FROM pz.t t WHERE t.a BETWEEN SYMMETRIC t.b AND 1;

-- name: between_out :many
-- expect: ⊤
SELECT t.a BETWEEN t.b AND t.c AS p FROM pz.t t;

-- name: like :many
-- expect: NN
SELECT t.s FROM pz.t t WHERE t.s LIKE 'a%';

-- name: notlike :many
-- expect: NN
SELECT t.s FROM pz.t t WHERE t.s NOT LIKE 'a%';

-- name: like_pattern_col :many
-- expect: NN
SELECT t.s FROM pz.t t WHERE t.s2 LIKE t.s;

-- name: ilike_out :many
-- expect: ⊤
SELECT t.s ILIKE 'A' AS p FROM pz.t t;

-- name: regex :many
-- expect: NN
SELECT t.s FROM pz.t t WHERE t.s ~ '^a';

-- name: similar :many
-- expect: NN
SELECT t.s FROM pz.t t WHERE t.s SIMILAR TO 'a%';

-- name: contains_array :many
-- expect: NN[⊤]
SELECT t.arr FROM pz.t t WHERE t.arr @> ARRAY[1];

-- name: overlaps_array :many
-- expect: NN[⊤]
SELECT t.arr FROM pz.t t WHERE t.arr && ARRAY[1, 2];

-- name: contains_jsonb :many
-- expect: NN
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, j) VALUES (1, 1, 'x', true, ROW(1, 'a'), '{"k": 1}')
SELECT t.j FROM pz.t t WHERE t.j @> '{"k": 1}';

-- name: contains_out :many
-- expect: ⊤
SELECT t.arr @> ARRAY[NULL]::int[] AS p FROM pz.t t;

-- name: exists_corr :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE EXISTS (SELECT 1 FROM pz.u u WHERE u.a = t.a);

-- name: notexists_corr :many
-- expect: ⊤
SELECT t.a FROM pz.t t WHERE NOT EXISTS (SELECT 1 FROM pz.u u WHERE u.a = t.a);

-- name: exists_out :many
-- expect: NN
SELECT EXISTS (SELECT 1 FROM pz.u u) AS p;

-- name: exists_null_select :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE EXISTS (SELECT NULL FROM pz.u u WHERE u.id > t.a);

-- name: tvl_and_not :many
-- expect: ⊥
SELECT t.f FROM pz.t t WHERE t.f AND NOT t.f;

-- name: tvl_or_not :many
-- expect: NN
SELECT t.f FROM pz.t t WHERE t.f OR NOT t.f;

-- name: tvl_or_not_out :many
-- expect: ⊤
SELECT (t.f OR NOT t.f) AS p FROM pz.t t;

-- name: tvl_and_false_out :many
-- expect: NN
SELECT (t.f AND false) AS p FROM pz.t t;

-- name: tvl_or_true_out :many
-- expect: NN
SELECT (t.f OR true) AS p FROM pz.t t;

-- name: tvl_null_and_out :many
-- expect: ⊤
SELECT (NULL AND t.f) AS p FROM pz.t t;

-- name: tvl_not_isnull_and_not :many
-- expect: NN
SELECT t.f FROM pz.t t WHERE NOT (t.f IS NULL) AND NOT t.f;

-- name: tvl_not_cmp :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE NOT (t.a > 0);

-- name: tvl_notnot_cmp :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE NOT NOT (t.a > 0);

-- name: tvl_excluded_middle :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE (t.a > 0) OR (t.a <= 0);

-- name: tvl_or_cols :many
-- expect: ⊤ ⊤
SELECT t.a, t.b FROM pz.t t WHERE t.a > 0 OR t.b > 0;

-- name: tvl_contradiction :many
-- expect: ⊥
SELECT t.a FROM pz.t t WHERE t.a > 0 AND t.a < 0;

-- name: tvl_unknown_only :many
-- expect: NUL
SELECT t.f FROM pz.t t WHERE t.f IS NOT FALSE AND t.f IS NOT TRUE;

-- name: tvl_bool_nn_col :many
-- expect: NN
SELECT t.g FROM pz.t t WHERE t.g;

-- name: tvl_bool_col :many
-- expect: NN
SELECT t.f FROM pz.t t WHERE t.f;

-- name: tvl_not_bool_col :many
-- expect: NN
SELECT t.f FROM pz.t t WHERE NOT t.f;

-- name: tvl_where_null :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE NULL;

-- name: tvl_where_not_null :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE NOT NULL::boolean;

-- name: case_pred_else_false :many
-- expect: NN
SELECT t.f FROM pz.t t WHERE CASE WHEN t.a > 0 THEN t.f ELSE false END;

-- name: case_pred_no_else :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE CASE WHEN t.a > 0 THEN true END;

-- name: coalesce_pred_false :many
-- expect: NN
SELECT t.f FROM pz.t t WHERE COALESCE(t.f, false);

-- name: coalesce_pred_true :many
-- expect: ⊤
SELECT t.f FROM pz.t t WHERE COALESCE(t.f, true);

-- name: coalesce_bool_out :many
-- expect: NN
SELECT COALESCE(t.f, t.g) AS p FROM pz.t t;

-- name: case_guard_bool :many
-- expect: ⊤
SELECT CASE WHEN t.f THEN 1 END AS v FROM pz.t t WHERE t.f IS NOT NULL;

-- name: case_guard_isnull_else :many
-- expect: NN
SELECT CASE WHEN t.a IS NULL THEN 0 ELSE t.a END AS v FROM pz.t t;

-- name: case_guard_isnotnull :many
-- expect: ⊤
SELECT CASE WHEN t.a IS NOT NULL THEN t.a END AS v FROM pz.t t;

-- name: case_guard_comp_isnull :many
-- expect: ⊤
-- note: r IS NULL is false on ROW(1, NULL): y may be NULL in the ELSE
SELECT CASE WHEN t.r IS NULL THEN 'n' ELSE (t.r).y END AS v FROM pz.t t;

-- name: case_guard_comp_isnotnull :many
-- expect: NN
-- note: r IS NOT NULL: every field of r is not NULL
SELECT CASE WHEN t.r IS NOT NULL THEN (t.r).y ELSE 'n' END AS v FROM pz.t t;

-- name: case_simple :many
-- expect: ⊤
SELECT CASE t.a WHEN 1 THEN 'one' END AS v FROM pz.t t;

-- name: case_simple_comp :many
-- expect: NN
SELECT CASE t.r WHEN t.rn THEN 1 ELSE 0 END AS v FROM pz.t t;

-- name: join_left_match :many
-- expect: NN
SELECT u.a FROM pz.t t LEFT JOIN pz.u u ON u.a = t.a WHERE u.id IS NOT NULL;

-- name: join_left_on_isnull :many
-- expect: ⊤
SELECT u.id FROM pz.t t LEFT JOIN pz.u u ON t.a IS NULL;

-- name: join_left_on_null :many
-- expect: NUL
SELECT u.id FROM pz.t t LEFT JOIN pz.u u ON NULL;

-- name: join_left_comp :many
-- expect: NN
SELECT u.id FROM pz.t t LEFT JOIN pz.u u ON u.r = t.r WHERE u.id IS NOT NULL;

-- name: join_inner_comp :many
-- expect: NN
SELECT u.r FROM pz.t t JOIN pz.u u ON u.r = t.r;

-- name: join_notdistinct :many
-- expect: ⊤
SELECT t.a FROM pz.t t JOIN pz.u u ON u.a IS NOT DISTINCT FROM t.a;

-- name: join_left_extra :many
-- expect: NN
SELECT u.s FROM pz.t t LEFT JOIN pz.u u ON u.a = t.a AND u.s IS NOT NULL WHERE u.id IS NOT NULL;

-- name: join_left_antijoin :many
-- expect: ⊤
SELECT t.a FROM pz.t t LEFT JOIN pz.u u ON u.a = t.a WHERE u.a IS NULL;

-- name: cast_like :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE t.a::text LIKE '1%';

-- name: cast_numeric_gt :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE (t.a::numeric) > 0;

-- name: cast_varchar_eq :many
-- expect: NN
SELECT t.s FROM pz.t t WHERE t.s::varchar(1) = 'a';

-- name: cast_chain_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.a::text::int IS NULL;

-- name: cast_lit_comp_isnull :many
-- expect: NN
SELECT t.id FROM pz.t t WHERE '(,)'::pz.pr IS NULL;

-- name: cast_lit_comp_isnotnull :many
-- expect: ⊥
-- note: '(1,)' has a NULL field: IS NOT NULL is false
SELECT t.id FROM pz.t t WHERE '(1,)'::pz.pr IS NOT NULL;

-- name: cast_null_comp_isnull :many
-- expect: NN
SELECT t.id FROM pz.t t WHERE NULL::pz.pr IS NULL;

-- name: cast_comp_notdistinct_self :many
-- expect: ⊤
SELECT t.r FROM pz.t t WHERE t.r::pz.pr IS NOT DISTINCT FROM t.r;

-- name: cast_enum_text :many
-- expect: NN
SELECT t.m FROM pz.t t WHERE t.m::text = 'ok';

-- name: cast_array_isnull :many
-- expect: NUL[⊥]
SELECT t.arr FROM pz.t t WHERE t.arr::text[] IS NULL;

-- name: cast_domain_int :many
-- expect: NN
SELECT t.p FROM pz.t t WHERE t.p::int IS NOT NULL;

-- name: cast_row_eq_out :many
-- expect: NN
-- note: the cast ROW is no ROW for =: record_eq, where NULL fields are equal (IN compares field by field)
SELECT ROW(t.a, t.s)::pz.pr = ROW(t.a, t.s) AS p FROM pz.t t;

-- name: row_eq_out :many
-- expect: ⊤
SELECT ROW(t.a, t.s) = ROW(t.a, t.s) AS p FROM pz.t t;

-- name: cast_comp_text_out :many
-- expect: NN
SELECT t.r::text AS v FROM pz.t t WHERE t.r IS NOT NULL;

-- name: outer_cast_text_isnull :many
-- expect: NUL
SELECT s.v FROM (SELECT t.a::text AS v FROM pz.t t) s WHERE s.v IS NULL;

-- name: outer_castrow_field :many
-- expect: NN
SELECT (s.v).y FROM (SELECT ROW(t.a, t.s)::pz.pr AS v FROM pz.t t) s WHERE s.v IS NOT NULL;

-- name: outer_lit_comp_field :many
-- expect: NN
SELECT (s.v).x FROM (SELECT '(1,a)'::pz.pr AS v) s;

-- name: outer_record_cast :many
-- expect: NN
SELECT ROW(t.a, t.s)::record IS NULL AS p FROM pz.t t;
