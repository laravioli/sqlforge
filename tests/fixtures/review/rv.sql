-- casts to text, to a row's own type, child to parent, record to composite; whole rows of tables and views

-- name: s_table_row :many
-- expect: NN
SELECT a FROM rv.acc a;

-- name: s_padded_row :many
-- expect: ⊤
SELECT a FROM rv.opt o LEFT JOIN rv.acc a ON a.id = o.id;

-- name: s_scalar_subquery :many
-- expect: ⊤
SELECT (SELECT a FROM rv.acc a ORDER BY a.id LIMIT 1);

-- name: s_coalesce_built :many
-- expect: NN
SELECT COALESCE(a, ROW(1, 'x', NULL, NULL)::rv.acc) FROM rv.acc a;

-- name: s_nullif :many
-- expect: ⊤
SELECT NULLIF(a, b) FROM rv.acc a, rv.acc b;

-- name: s_case :many
-- expect: ⊤
SELECT CASE WHEN a.id > 1 THEN a END FROM rv.acc a;

-- name: s_case_null_cast :many
-- expect: ⊤
SELECT CASE WHEN a.id > 1 THEN a ELSE NULL::rv.acc END FROM rv.acc a;

-- name: s_composite_column :many
-- expect: ⊤
SELECT t.ar FROM rv.t t;

-- name: s_composite_column_sub :many
-- expect: NN
SELECT x.ar FROM (SELECT t.ar FROM rv.t t) x WHERE x.ar IS NOT NULL;

-- name: s_cte :many
-- expect: NN
WITH c AS (SELECT a FROM rv.acc a) SELECT c.a FROM c;

-- name: s_lateral :many
-- expect: NN
SELECT l.b FROM rv.acc a, LATERAL (SELECT b FROM rv.acc b WHERE b.id = a.id) l;

-- name: s_child_row :many
-- expect: NN
SELECT h FROM rv.chi h;

-- name: s_parent_row :many
-- expect: NN
SELECT p FROM rv.par p;

-- name: e_coalesce_comp :many
-- expect: NN
SELECT COALESCE(t.r, ROW(1, 'a')::rv.pr) FROM rv.t t;

-- name: e_coalesce_same_isnull :many
-- expect: ⊤
SELECT s.c FROM (SELECT COALESCE(t.r, t.r) AS c FROM rv.t t) s WHERE s.c IS NULL;

-- name: e_coalesce_text_isnull :many
-- expect: ⊥
SELECT s.c FROM (SELECT COALESCE(t.s, 'z') AS c FROM rv.t t) s WHERE s.c IS NULL;

-- name: e_nullif_self :many
-- expect: ⊥
SELECT s.c FROM (SELECT NULLIF(t.r, t.r) AS c FROM rv.t t) s WHERE s.c IS NOT NULL;

-- name: e_case_isnull_bool :many
-- expect: NN
SELECT CASE WHEN t.id > 1 THEN t.r ELSE ROW(NULL, NULL)::rv.pr END IS NULL FROM rv.t t;

-- name: e_case_sub_notnull :many
-- expect: NN
SELECT s.c FROM (SELECT CASE WHEN t.id > 1 THEN t.r END AS c FROM rv.t t) s WHERE s.c IS NOT NULL;

-- name: e_field :many
-- expect: ⊤
SELECT (t.r).x FROM rv.t t;

-- name: e_nested_field_notnull :many
-- expect: NN
SELECT (t.nr).p FROM rv.t t WHERE (t.nr).p IS NOT NULL;

-- name: e_nested_field2 :many
-- expect: ⊤
SELECT ((t.nr).p).x FROM rv.t t;

-- name: e_row_isnull :many
-- expect: ⊥
SELECT t.id FROM rv.t t WHERE ROW(t.id, t.s) IS NULL;

-- name: e_row_notnull :many
-- expect: NN
SELECT t.s FROM rv.t t WHERE ROW(t.s) IS NOT NULL;

-- name: e_row_eq :many
-- expect: NN
SELECT t.s FROM rv.t t WHERE ROW(t.s, 1) = ROW('a', 1);

-- name: e_comp_eq_other :many
-- expect: ⊤
-- witness: INSERT INTO rv.t (id, r, s) VALUES (1, ROW(1, 'x'), NULL), (2, ROW(1, 'x'), 'v')
SELECT t.s FROM rv.t t WHERE t.r = ROW(1, 'x')::rv.pr;

-- name: e_comp_eq_self :many
-- expect: NN
-- witness: INSERT INTO rv.t (id, r) VALUES (1, ROW(1, 'x'))
SELECT t.r FROM rv.t t WHERE t.r = ROW(1, 'x')::rv.pr;

-- name: e_in_subquery :many
-- expect: NN
SELECT t.s FROM rv.t t WHERE t.s IN (SELECT a.name FROM rv.acc a);

-- name: e_row_in_subquery :many
-- expect: NN
SELECT t.s FROM rv.t t WHERE ROW(t.s, 1) IN (SELECT a.note, 1 FROM rv.acc a);

-- name: e_scalar_subquery :many
-- expect: ⊤
SELECT (SELECT t.s FROM rv.t t WHERE t.id = a.id) FROM rv.acc a;

-- name: e_count_subquery :many
-- expect: NN
SELECT (SELECT count(*) FROM rv.t t);

-- name: e_isnull_bool :many
-- expect: NN
SELECT a.note IS NULL FROM rv.acc a;

-- name: e_null_text :many
-- expect: NUL
SELECT NULL::text;

-- name: e_literal_comp_isnull_bool :many
-- expect: NN
SELECT '(,)'::rv.pr IS NULL;

-- name: e_literal_text_isnull :many
-- expect: ⊥
SELECT s.p FROM (SELECT '(,)' AS p) s WHERE s.p IS NULL;

-- name: e_greatest_comp :many
-- expect: NN
SELECT GREATEST(t.r, ROW(1, 'a')::rv.pr) FROM rv.t t;

-- name: e_concat :many
-- expect: ⊤
SELECT t.s || 'x' FROM rv.t t;

-- name: e_concat_notnull :many
-- expect: NN
-- note: || with an operand of unknown type may be an array's, not strict: s || 'x' IS NOT NULL doesn't set s
SELECT t.s FROM rv.t t WHERE t.s || 'x' IS NOT NULL;

-- name: e_array_ctor :many
-- expect: NN
SELECT ARRAY[t.r] FROM rv.t t;

-- name: e_array_ctor_isnull :many
-- expect: ⊥
SELECT x.a FROM (SELECT ARRAY[t.r] AS a FROM rv.t t) x WHERE x.a IS NULL;

-- name: e_distinct_null :many
-- expect: NN
SELECT t.r FROM rv.t t WHERE t.r IS DISTINCT FROM NULL;

-- name: e_not_distinct_row :many
-- expect: NN
SELECT t.r FROM rv.t t WHERE t.r IS NOT DISTINCT FROM ROW(NULL, NULL)::rv.pr;

-- name: e_domain_where :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE t.d IS NULL;

-- name: e_domain_sub_isnull :many
-- expect: ⊤
SELECT s.d FROM (SELECT t.d FROM rv.t t) s WHERE s.d IS NULL;

-- name: e_domain_text_notnull :many
-- expect: NN
SELECT s.d::text FROM (SELECT t.d FROM rv.t t) s WHERE s.d IS NOT NULL;

-- name: e_arith :many
-- expect: ⊤
SELECT a.n + 1 FROM rv.acc a;

-- name: e_arith_filtered :many
-- expect: NN
SELECT s.x FROM (SELECT a.n + 1 AS x FROM rv.acc a WHERE a.n IS NOT NULL) s;

-- name: e_row_isnull_where :many
-- expect: NUL
SELECT o.id FROM rv.opt o WHERE o IS NULL;

-- name: e_row_notnull_where :many
-- expect: NN
SELECT o.note FROM rv.opt o WHERE o IS NOT NULL;

-- name: e_padded_isnull :many
-- expect: NUL
SELECT o2.id FROM rv.acc a LEFT JOIN rv.opt o2 ON o2.id = a.id WHERE o2 IS NULL;

-- name: e_case_simple_row :many
-- expect: ⊤
-- witness: INSERT INTO rv.t (id, r, s) VALUES (1, ROW(1, 'x'), 'v')
SELECT CASE t.r WHEN ROW(1, 'x')::rv.pr THEN t.s END FROM rv.t t;

-- name: e_exists :many
-- expect: NN
SELECT a.id FROM rv.acc a WHERE EXISTS (SELECT 1 FROM rv.t t WHERE t.r IS NULL);

-- name: e_any_array :many
-- expect: NN
SELECT t.s FROM rv.t t WHERE t.s = ANY (ARRAY['a', 'b']);

-- name: e_between :many
-- expect: NN
SELECT a.n FROM rv.acc a WHERE a.n BETWEEN 1 AND 5;

-- name: e_group_count :many
-- expect: NN ⊤
SELECT count(*), max(a.note) FROM rv.acc a;

-- name: c_row_text :many
-- expect: NN
SELECT a::text FROM rv.acc a;

-- name: c_row_text_sub :many
-- expect: ⊥
SELECT x.t FROM (SELECT a::text AS t FROM rv.acc a) x WHERE x.t IS NULL;

-- name: c_star_text :many
-- expect: NN
SELECT a.*::text FROM rv.acc a;

-- name: c_star_text_where :many
-- expect: ⊤
SELECT a.note FROM rv.acc a WHERE a.*::text IS NOT NULL;

-- name: c_star_paren_text_where :many
-- expect: ⊤
SELECT a.note FROM rv.acc a WHERE (a.*)::text IS NOT NULL;

-- name: c_star_text_isnull :many
-- expect: ⊥
SELECT o.id FROM rv.opt o WHERE o.*::text IS NULL;

-- name: c_padded_text :many
-- expect: ⊤
SELECT o::text FROM rv.acc a LEFT JOIN rv.opt o ON o.id = a.id;

-- name: c_padded_text_isnull :many
-- expect: NN
SELECT a.id FROM rv.acc a LEFT JOIN rv.opt o ON o.id = a.id WHERE o::text IS NULL;

-- name: c_col_text :many
-- expect: ⊤
SELECT t.r::text FROM rv.t t;

-- name: c_col_text_isnull :many
-- expect: NUL
SELECT t.r FROM rv.t t WHERE t.r::text IS NULL;

-- name: c_col_text_notnull :many
-- expect: NN NN
SELECT t.id, t.r::text FROM rv.t t WHERE t.r::text IS NOT NULL;

-- name: c_rowctor_text :many
-- expect: ⊥
SELECT s.p FROM (SELECT ROW(NULL, NULL)::rv.pr::text AS p) s WHERE s.p IS NULL;

-- name: c_opt_text_sub :many
-- expect: ⊥
SELECT s.v FROM (SELECT o::text AS v FROM rv.opt o) s WHERE s.v IS NULL;

-- name: c_identity :many
-- expect: NN
SELECT a::rv.acc FROM rv.acc a;

-- name: c_identity_star :many
-- expect: NN
SELECT a.*::rv.acc FROM rv.acc a;

-- name: c_text_round_trip :many
-- expect: NN
SELECT a::text::rv.acc FROM rv.acc a;

-- name: c_identity_isnull :many
-- expect: ⊥
SELECT s.v FROM (SELECT a::rv.acc AS v FROM rv.acc a) s WHERE s.v IS NULL;

-- name: c_identity_opt_isnull :many
-- expect: NN
SELECT s.v FROM (SELECT o::rv.opt AS v FROM rv.opt o) s WHERE s.v IS NULL;

-- name: c_identity_where :many
-- expect: NUL
SELECT o.id FROM rv.opt o WHERE o::rv.opt IS NULL;

-- name: c_identity_where_not :many
-- expect: NN
SELECT o.note FROM rv.opt o WHERE o::rv.opt IS NOT NULL;

-- name: c_rowctor_isnull :many
-- expect: NN
SELECT s.p FROM (SELECT ROW(NULL, NULL)::rv.pr AS p) s WHERE s.p IS NULL;

-- name: c_domain_isnull :many
-- expect: NN
SELECT s.p FROM (SELECT ROW(NULL, NULL)::rv.dpr AS p) s WHERE s.p IS NULL;

-- name: c_literal_comp_isnull :many
-- expect: NN
SELECT s.p FROM (SELECT '(,)'::rv.pr AS p) s WHERE s.p IS NULL;

-- name: c_text_col_to_comp :many
-- expect: ⊤
SELECT CASE WHEN t.s IS NULL THEN NULL ELSE '(1,a)' END::rv.pr FROM rv.t t;

-- name: c_record_same_names :many
-- expect: ⊥
-- note: a derived row cast to rv.pr: its fields are not followed through the cast, IS NULL stays unknown
SELECT s.x FROM (SELECT NULL::int AS x, 'a'::text AS y) s WHERE (s::rv.pr) IS NULL;

-- name: c_record_other_names :many
-- expect: ⊥
-- note: a derived row cast to rv.pr: its fields are not followed through the cast, IS NULL stays unknown
SELECT s.a FROM (SELECT NULL::int AS a, 'z'::text AS b) s WHERE (s::rv.pr) IS NULL;

-- name: c_record_field_type_changes :many
-- expect: NN
SELECT x.k FROM (SELECT s::rv.nest AS k FROM (SELECT '(,)'::text AS p, 1 AS z) s) x
WHERE x.k IS NOT NULL AND (x.k).p IS NULL;

-- name: c_child_to_parent :many
-- expect: NN
SELECT h::rv.par FROM rv.chi h;

-- name: c_child_to_parent_notnull :many
-- expect: ⊤
SELECT h.e FROM rv.chi h WHERE h::rv.par IS NOT NULL;

-- name: c_child_to_parent_isnull :many
-- expect: ⊤
SELECT h.e FROM rv.chi h WHERE h::rv.par IS NULL;

-- name: c_child_to_parent_sub :many
-- expect: NN
SELECT x.k FROM (SELECT h::rv.par AS k FROM rv.chi h) x WHERE x.k IS NULL;

-- name: c_field_of_cast :many
-- expect: NN
SELECT (a::rv.acc).name FROM rv.acc a;

-- name: u_null_left :many
-- expect: ⊤
SELECT s.x FROM (SELECT NULL AS x UNION ALL SELECT ROW(NULL, NULL)::rv.pr) s WHERE s.x IS NULL;

-- name: u_literal_left :many
-- expect: NN
SELECT s.x FROM (SELECT '(,)' AS x UNION ALL SELECT ROW(1, 'a')::rv.pr) s WHERE s.x IS NULL;

-- name: u_null_left_column :many
-- expect: ⊤
SELECT s.x FROM (SELECT NULL AS x UNION ALL SELECT t.r FROM rv.t t) s WHERE s.x IS NULL;

-- name: u_null_left_opt :many
-- expect: ⊤
SELECT s.x FROM (SELECT NULL AS x UNION ALL SELECT o FROM rv.opt o) s WHERE s.x IS NULL;

-- name: u_null_left_acc :many
-- expect: NUL
SELECT s.x FROM (SELECT NULL AS x UNION ALL SELECT a FROM rv.acc a) s WHERE s.x IS NULL;

-- name: u_intersect_literal :many
-- expect: NN
SELECT s.x FROM (SELECT '(,)' AS x INTERSECT SELECT t.r FROM rv.t t) s WHERE s.x IS NULL;

-- name: u_except_literal :many
-- expect: NN
SELECT s.x FROM (SELECT '(,)' AS x EXCEPT SELECT ROW(1, 'x')::rv.pr) s WHERE s.x IS NULL;

-- name: u_coalesce_literal_typed_null :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE COALESCE('(,)', NULL::rv.pr) IS NULL;

-- name: u_null_right :many
-- expect: ⊤
SELECT s.x FROM (SELECT t.r AS x FROM rv.t t UNION ALL SELECT NULL) s WHERE s.x IS NULL;

-- name: u_null_left_notnull :many
-- expect: ⊥
SELECT s.x FROM (SELECT NULL AS x UNION ALL SELECT ROW(1, NULL)::rv.pr) s WHERE s.x IS NOT NULL;

-- name: u_view :many
-- expect: ⊤
SELECT v.x FROM rv.v_un v WHERE v.x IS NULL;

-- name: u_stored_both :many
-- expect: NN
SELECT s.x FROM (SELECT a AS x FROM rv.acc a UNION ALL SELECT b FROM rv.acc b) s;

-- name: u_stored_null :many
-- expect: ⊤
SELECT s.x FROM (SELECT a AS x FROM rv.acc a UNION ALL SELECT NULL) s;

-- name: u_domain_mix :many
-- expect: NN
SELECT s.x FROM (SELECT ROW(1, 'a')::rv.pr AS x UNION ALL SELECT ROW(NULL, NULL)::rv.dpr) s WHERE s.x IS NULL;

-- name: u_literals_text :many
-- expect: ⊥
SELECT s.x FROM (SELECT '(,)' AS x UNION ALL SELECT '(1,a)') s WHERE s.x IS NULL;

-- name: v_whole_acc :many
-- expect: NN
SELECT v FROM rv.v_acc v;

-- name: v_col_acc :many
-- expect: NN
SELECT v.a FROM rv.v_acc v;

-- name: v_whole_mix :many
-- expect: NN
SELECT v FROM rv.v_mix v;

-- name: v_mix_text_isnull :many
-- expect: ⊥
SELECT v.t FROM rv.v_mix v WHERE v.t IS NULL;

-- name: v_mix_cols :many
-- expect: NN ⊤ NN NN NN
SELECT v.id, v.note, v.t, v.p, v.name FROM rv.v_mix v;

-- name: v_mix_p_isnull :many
-- expect: ⊥
SELECT v.p FROM rv.v_mix v WHERE v.p IS NULL;

-- name: v_lj_row :many
-- expect: ⊤
SELECT v.o FROM rv.v_lj v;

-- name: v_lj_isnull :many
-- expect: NN NUL
SELECT v.id, v.o FROM rv.v_lj v WHERE v.o IS NULL;

-- name: v_view_of_view :many
-- expect: NN
SELECT v.m FROM rv.v_vv v;

-- name: v_view_of_view_whole :many
-- expect: NN
SELECT v FROM rv.v_vv v;

-- name: v_chi_p :many
-- expect: NN
SELECT v.p FROM rv.v_chi v;

-- name: v_chi_notnull :many
-- expect: ⊤
SELECT v.e FROM rv.v_chi v WHERE v.p IS NOT NULL;

-- name: v_text_whole :many
-- expect: NN
SELECT v FROM rv.v_text v;

-- name: v_text_isnull :many
-- expect: ⊥
SELECT v.t FROM rv.v_text v WHERE v.t IS NULL;

-- name: v_un_whole :many
-- expect: NN
SELECT w FROM rv.v_un w;

-- name: v_un_col :many
-- expect: ⊤
SELECT w.x FROM rv.v_un w;

-- name: v_through_subquery :many
-- expect: NN
SELECT x.v FROM (SELECT v FROM rv.v_acc v) x;

-- name: v_row_text :many
-- expect: NN
SELECT v::text FROM rv.v_acc v;

-- name: v_type_cast :many
-- expect: NN
SELECT ROW(NULL)::rv.v_acc FROM rv.acc a;

-- name: v_union_cast :many
-- expect: NN
SELECT s.v FROM (SELECT v FROM rv.v_acc v UNION ALL SELECT ROW(NULL)::rv.v_acc) s;

-- name: v_opt_whole :many
-- expect: NN
SELECT v FROM rv.v_opt v;

-- name: v_coalesce :many
-- expect: NN
SELECT COALESCE(v, w) FROM rv.v_acc v, rv.v_acc w;

-- name: r_union_domain :many
-- expect: ⊤
SELECT s.x FROM (SELECT t.r AS x FROM rv.t t UNION ALL SELECT t.d FROM rv.t t) s WHERE s.x IS NULL;

-- name: r_union_function_left :many
-- expect: ⊤
SELECT s.x FROM (SELECT (array_agg(t.r))[1] AS x FROM rv.t t UNION ALL SELECT ROW(1, 'a')::rv.pr) s WHERE s.x IS NULL;

-- name: r_union_function_text :many
-- expect: NUL
SELECT s.x FROM (SELECT upper(t.s) AS x FROM rv.t t UNION ALL SELECT 'a') s WHERE s.x IS NULL;

-- name: r_case_rows :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE CASE WHEN t.id > 1 THEN t.r ELSE t.d END IS NULL;

-- name: r_coalesce_rows :many
-- expect: ⊤
SELECT COALESCE(t.r, t.d) FROM rv.t t;

-- name: r_coalesce_rows_isnull :many
-- expect: ⊤
SELECT s.c FROM (SELECT COALESCE(t.r, t.d) AS c FROM rv.t t) s WHERE s.c IS NULL;

-- name: r_greatest_rows :many
-- expect: ⊤
SELECT GREATEST(t.r, t.d) FROM rv.t t;

-- name: r_nullif_text :many
-- expect: ⊤
SELECT NULLIF(t.s, 'a') FROM rv.t t;

-- name: r_nullif_text_notnull :many
-- expect: NN
SELECT s.c FROM (SELECT NULLIF(a.name, 'a') AS c FROM rv.acc a) s WHERE s.c IS NOT NULL;

-- name: r_case_text :many
-- expect: ⊤
SELECT CASE WHEN a.n > 0 THEN a.note ELSE a.name END FROM rv.acc a;

-- name: r_case_text_notnull :many
-- expect: NN
SELECT CASE WHEN a.n > 0 THEN a.name ELSE 'x' END FROM rv.acc a;

-- name: r_coalesce_text :many
-- expect: NN
SELECT COALESCE(a.note, a.name) FROM rv.acc a;

-- name: r_union_text :many
-- expect: NUL
SELECT s.x FROM (SELECT a.note AS x FROM rv.acc a UNION ALL SELECT a.name FROM rv.acc a) s WHERE s.x IS NULL;

-- name: r_intersect_nulls :many
-- expect: ⊤
SELECT s.x FROM (SELECT a.note AS x FROM rv.acc a INTERSECT SELECT o.note FROM rv.opt o) s;

-- name: r_except_nulls :many
-- expect: ⊤
SELECT s.x FROM (SELECT a.note AS x FROM rv.acc a EXCEPT SELECT a.name FROM rv.acc a) s;

-- name: r_identity_cast_sub :many
-- expect: NN
SELECT s.v FROM (SELECT a::rv.acc AS v FROM rv.acc a) s;

-- name: r_identity_star_cast :many
-- expect: NN
SELECT a.*::rv.acc AS v FROM rv.acc a;

-- name: r_child_parent_where :many
-- expect: ⊤
SELECT h.e FROM rv.chi h WHERE (h::rv.par) IS NOT NULL;

-- name: r_record_cast_where :many
-- expect: NN
SELECT s.a FROM (SELECT 1 AS a, 'x'::text AS b) s WHERE (s::rv.pr) IS NOT NULL;

-- name: r_text_round_trip :many
-- expect: NN
SELECT (a::text)::rv.acc AS v FROM rv.acc a;

-- name: r_text_of_row_isnull :many
-- expect: ⊥
SELECT s.x FROM (SELECT a::text AS x FROM rv.acc a) s WHERE s.x IS NULL;

-- name: r_array_cast_isnull :many
-- expect: ⊥
SELECT s.a FROM (SELECT '{1,2}'::int[] AS a) s WHERE s.a IS NULL;

-- name: r_view_chi_p :many
-- expect: NN
SELECT v.p FROM rv.v_chi v WHERE v.p IS NULL;

-- name: r_view_of_view_field :many
-- expect: NN
SELECT (w.m).id FROM rv.v_vv w;

-- name: r_union_view_row :many
-- expect: NN
SELECT s.v FROM (SELECT va.a AS v FROM rv.v_acc va UNION ALL SELECT a FROM rv.acc a) s;

-- name: r_field_of_row :many
-- expect: NN
SELECT (a).name FROM rv.acc a;

-- name: r_field_of_padded :many
-- expect: ⊤
SELECT (a).name FROM rv.opt o LEFT JOIN rv.acc a ON a.id = o.id;

-- name: r_field_of_column :many
-- expect: ⊤
SELECT (t.r).x FROM rv.t t;

-- name: r_field_nested :many
-- expect: ⊤
SELECT ((t.nr).p).x FROM rv.t t;

-- name: r_field_after_notnull :many
-- expect: NN
SELECT (t.r).x FROM rv.t t WHERE t.r IS NOT NULL;

-- name: r_field_after_isnull :many
-- expect: NUL
SELECT (t.r).y FROM rv.t t WHERE t.r IS NULL;

-- name: r_padded_row_isnull :many
-- expect: NUL
SELECT o.id FROM rv.acc a LEFT JOIN rv.opt o ON o.id = a.id WHERE o IS NULL;

-- name: r_row_notnull_fields :many
-- expect: NN
SELECT o.note FROM rv.opt o WHERE o IS NOT NULL;

-- name: r_rowctor_isnull :many
-- expect: NUL
SELECT a.note FROM rv.acc a WHERE ROW(a.note, a.n) IS NULL;

-- name: r_rowctor_notnull :many
-- expect: NN
SELECT a.n FROM rv.acc a WHERE ROW(a.note, a.n) IS NOT NULL;

-- name: r_domain_isnull :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE t.d IS NULL;

-- name: r_domain_sub_notnull :many
-- expect: NN
SELECT s.d FROM (SELECT t.d FROM rv.t t) s WHERE s.d IS NOT NULL;

-- name: r_padded_row_sub :many
-- expect: NN
SELECT s.o FROM (SELECT o FROM rv.acc a LEFT JOIN rv.opt o ON o.id = a.id) s WHERE s.o IS NOT NULL;

-- name: r_scalar_sub_row :many
-- expect: ⊤
SELECT (SELECT x FROM rv.acc x ORDER BY x.id LIMIT 1) AS v;

-- name: r_scalar_sub_row_isnull :many
-- expect: NN
SELECT 1 AS k WHERE (SELECT x FROM rv.acc x ORDER BY x.id LIMIT 1) IS NULL;

-- name: r_in_rows :many
-- expect: NN
-- witness: INSERT INTO rv.t (id, r) VALUES (1, ROW(1, 'x'))
SELECT t.id FROM rv.t t WHERE t.r IN (ROW(1, 'x')::rv.pr, ROW(2, 'y')::rv.pr);

-- name: r_any_array_rows :many
-- expect: NN
-- witness: INSERT INTO rv.t (id, r) VALUES (1, ROW(1, 'x'))
SELECT t.id FROM rv.t t WHERE t.r = ANY (ARRAY[ROW(1, 'x')::rv.pr]);

-- name: r_array_of_rows_sub :many
-- expect: NN
SELECT s.a FROM (SELECT ARRAY[t.r, t.d] AS a FROM rv.t t) s WHERE s.a IS NOT NULL;

-- name: r_cte_row_twice :many
-- expect: NN NN
WITH c AS (SELECT a FROM rv.acc a) SELECT x.a, y.a FROM c x, c y;

-- name: r_union_rows :many
-- expect: NN
SELECT s.v FROM (SELECT a AS v FROM rv.acc a UNION ALL SELECT x FROM rv.acc x WHERE x.n > 0) s;

-- name: r_union_row_cast :many
-- expect: NN
SELECT s.v FROM (SELECT a AS v FROM rv.acc a UNION ALL SELECT ROW(1, 'z', NULL, NULL)::rv.acc) s;

-- name: r_exists_rows :many
-- expect: NN
-- witness: INSERT INTO rv.acc VALUES (1, 'n', 'o', 2); INSERT INTO rv.t (id, ar) VALUES (1, ROW(1, 'n', 'o', 2))
SELECT a.id FROM rv.acc a WHERE EXISTS (SELECT 1 FROM rv.t t WHERE t.ar = a);

-- name: r_row_compare :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE t.r = t.d;

-- name: r_row_distinct_null :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE t.r IS DISTINCT FROM NULL;

-- name: r_full_join_rows :many
-- expect: ⊤ ⊤
SELECT o, t.r FROM rv.opt o FULL JOIN rv.t t ON t.id = o.id;

-- name: w_derived_field :many
-- expect: NN
SELECT (s.v).name FROM (SELECT a AS v FROM rv.acc a) s;

-- name: w_cte_field :many
-- expect: NN
WITH c AS (SELECT a AS v FROM rv.acc a) SELECT (c.v).name FROM c;

-- name: w_view_field :many
-- expect: NN
SELECT (va.a).name FROM rv.v_acc va;

-- name: w_lateral_field :many
-- expect: NN
SELECT (l.v).name FROM rv.opt o, LATERAL (SELECT a AS v FROM rv.acc a WHERE a.id = o.id LIMIT 1) l;

-- name: w_union_field :many
-- expect: NN
SELECT (s.v).name FROM (SELECT a AS v FROM rv.acc a UNION ALL SELECT b FROM rv.acc b) s;

-- name: w_coalesce_field :many
-- expect: NN
SELECT (COALESCE(a, a)).name FROM rv.acc a;

-- name: w_anti_join :many
-- expect: NUL
SELECT l.v FROM rv.opt o LEFT JOIN LATERAL (SELECT a AS v FROM rv.acc a WHERE a.id = o.id LIMIT 1) l ON true WHERE l.v IS NULL;

-- name: w_union_null_isnull :many
-- expect: NUL
SELECT s.v FROM (SELECT NULL AS v UNION ALL SELECT a FROM rv.acc a) s WHERE s.v IS NULL;

-- name: w_nullable_field :many
-- expect: ⊤
SELECT (s.v).note FROM (SELECT a AS v FROM rv.acc a) s;

-- name: w_padded_row_field :many
-- expect: ⊤
SELECT (s.v).name FROM (SELECT a AS v FROM rv.opt o LEFT JOIN rv.acc a ON a.id = o.id) s;

-- name: w_composite_column_field :many
-- expect: ⊤
SELECT (t.ar).name FROM rv.t t;

-- name: w_composite_column_isnull :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE t.ar IS NULL;

-- name: w_view_row_isnull :many
-- expect: ⊥
SELECT s.v FROM (SELECT va AS v FROM rv.v_acc va) s WHERE s.v IS NULL;

-- name: t_lit_isnull :many
-- expect: ⊥
SELECT 1 AS k WHERE '(,)' IS NULL;

-- name: t_null_isnull :many
-- expect: NN
SELECT 1 AS k WHERE NULL IS NULL;

-- name: t_lit_notnull :many
-- expect: NN
SELECT 1 AS k WHERE '(,)' IS NOT NULL;

-- name: t_null_notnull :many
-- expect: ⊥
SELECT 1 AS k WHERE NULL IS NOT NULL;

-- name: t_cte_lit_isnull :many
-- expect: ⊥
WITH c AS (SELECT '(,)' AS k) SELECT c.k FROM c WHERE c.k IS NULL;

-- name: t_lateral_lit_isnull :many
-- expect: ⊥
SELECT l.k FROM rv.acc a, LATERAL (SELECT '(,)' AS k) l WHERE l.k IS NULL;

-- name: t_scalar_sub_lit_isnull :many
-- expect: ⊥
-- note: PostgreSQL types the literal text; the engine keeps it untyped (maybe a row of NULL fields)
SELECT 1 AS k WHERE (SELECT '(,)') IS NULL;

-- name: t_sub_row_lit_isnull :many
-- expect: ⊥
SELECT s.k FROM (SELECT '(,)' AS k) s WHERE s IS NULL;

-- name: t_sub_null :many
-- expect: NUL
SELECT s.k FROM (SELECT NULL AS k) s;

-- name: t_two_levels_lit :many
-- expect: ⊥
SELECT y.k FROM (SELECT x.k FROM (SELECT '(,)' AS k) x) y WHERE y.k IS NULL;

-- name: t_u_lit_right_isnull :many
-- expect: NN
SELECT s.x FROM (SELECT ROW(1, 'a')::rv.pr AS x UNION ALL SELECT '(,)') s WHERE s.x IS NULL;

-- name: t_u_lit_notnull :many
-- expect: NN
SELECT s.x FROM (SELECT '(1,a)' AS x UNION ALL SELECT ROW(1, NULL)::rv.pr) s WHERE s.x IS NOT NULL;

-- name: t_u_three_pairwise :many
-- expect: NN
SELECT s.x FROM (SELECT t.r AS x FROM rv.t t UNION ALL SELECT NULL UNION ALL SELECT '(,)') s WHERE s.x IS NOT NULL;

-- name: t_u_nested_right :many
-- expect: ⊤
SELECT s.x FROM (SELECT '(,)' AS x UNION ALL (SELECT NULL UNION ALL SELECT t.r FROM rv.t t)) s WHERE s.x IS NULL;

-- name: t_u_nested_lits_first :many
-- expect: NUL
SELECT s.x FROM (SELECT NULL AS x UNION ALL SELECT NULL UNION ALL SELECT 'a') s WHERE s.x IS NULL;

-- name: t_u_literals_notnull :many
-- expect: NN
SELECT s.x FROM (SELECT NULL AS x UNION ALL SELECT '(,)') s WHERE s.x IS NOT NULL;

-- name: t_u_typed_null_both :many
-- expect: NUL
SELECT s.x FROM (SELECT NULL::rv.pr AS x UNION ALL SELECT NULL) s;

-- name: t_intersect_lit_right :many
-- expect: NN
SELECT s.x FROM (SELECT t.r AS x FROM rv.t t INTERSECT SELECT '(,)') s WHERE s.x IS NULL;

-- name: t_except_lit_right :many
-- expect: ⊤
SELECT s.x FROM (SELECT t.r AS x FROM rv.t t EXCEPT SELECT '(1,x)') s WHERE s.x IS NULL;

-- name: t_except_null_left :many
-- expect: NUL
SELECT s.x FROM (SELECT NULL AS x EXCEPT SELECT t.r FROM rv.t t) s;

-- name: t_intersect_text :many
-- expect: NN
SELECT s.x FROM (SELECT 'a' AS x INTERSECT SELECT t.s FROM rv.t t) s;

-- name: t_u_field_of_lit :many
-- expect: ⊤
SELECT (s.x).y FROM (SELECT '(1,)' AS x UNION ALL SELECT t.r FROM rv.t t) s;

-- name: t_u_field_lits_set :many
-- expect: NN
-- note: a UNION of a row literal and a cast ROW: the literal's fields are unknown
SELECT (s.x).x FROM (SELECT '(1,a)' AS x UNION ALL SELECT ROW(2, 'b')::rv.pr) s;

-- name: t_u_nest_lit :many
-- expect: ⊤
SELECT s.x FROM (SELECT '("(,)",)' AS x UNION ALL SELECT t.nr FROM rv.t t) s WHERE s.x IS NULL;

-- name: t_view_un_notnull :many
-- expect: ⊥
SELECT v.x FROM rv.v_un v WHERE v.x IS NOT NULL;

-- name: t_case_lit_col :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE CASE WHEN t.id > 1 THEN '(,)' ELSE t.r END IS NULL;

-- name: t_case_lit_col_notnull :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE CASE WHEN t.id > 1 THEN '(1,a)' ELSE t.r END IS NOT NULL;

-- name: t_case_lits_text :many
-- expect: ⊥
SELECT 1 AS k WHERE CASE WHEN true THEN '(,)' END IS NULL;

-- name: t_case_lit_else_null :many
-- expect: NN
SELECT a.id FROM rv.acc a WHERE CASE WHEN a.n > 0 THEN '(,)' END IS NULL;

-- name: t_coalesce_lit_col :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE COALESCE('(,)', t.r) IS NULL;

-- name: t_coalesce_lits_text :many
-- expect: ⊥
SELECT 1 AS k WHERE COALESCE(NULL, '(,)') IS NULL;

-- name: t_greatest_lit_typed_null :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE GREATEST('(,)', NULL::rv.pr) IS NULL;

-- name: t_least_lit_col :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE LEAST(t.r, '(,)') IS NULL;

-- name: t_nullif_col_null :many
-- expect: NN
SELECT t.id FROM rv.t t WHERE NULLIF(t.r, NULL) IS NULL;

-- name: t_nullif_null_col :many
-- expect: NUL
SELECT NULLIF(NULL, t.r) AS k FROM rv.t t;

-- name: t_scalar_sub_union_lit :many
-- expect: NN
SELECT 1 AS k WHERE (SELECT '(,)' UNION ALL SELECT ROW(1, 'a')::rv.pr LIMIT 1) IS NULL;

-- name: t_cte_union_lit :many
-- expect: NN
WITH c AS (SELECT '(,)' AS x UNION ALL SELECT ROW(1, 'a')::rv.pr) SELECT c.x FROM c WHERE c.x IS NULL;

-- name: t_lateral_union_null_acc :many
-- expect: NUL
SELECT l.x FROM rv.acc a, LATERAL (SELECT NULL AS x UNION ALL SELECT a) l WHERE l.x IS NULL;

-- name: t_array_coalesce_lit :many
-- expect: ⊥
SELECT t.id FROM rv.t t WHERE COALESCE(ARRAY[t.r], '{}') IS NULL;

-- name: t_array_union_lit :many
-- expect: ⊥
SELECT s.a FROM (SELECT ARRAY[t.r] AS a FROM rv.t t UNION ALL SELECT '{}') s WHERE s.a IS NULL;

-- name: t_array_union_null :many
-- expect: NUL
SELECT s.a FROM (SELECT ARRAY[1] AS a UNION ALL SELECT NULL) s WHERE s.a IS NULL;

-- name: t_array_case_lit :many
-- expect: ⊥
SELECT t.id FROM rv.t t WHERE CASE WHEN t.id > 1 THEN ARRAY[t.r] ELSE '{"(,)"}' END IS NULL;

-- name: t_array_cast_ctor :many
-- expect: NUL
SELECT s.a FROM (SELECT CASE WHEN t.id > 1 THEN NULL::int[] ELSE ARRAY[t.id] END AS a FROM rv.t t) s WHERE s.a IS NULL;

-- name: t_stored_case_null :many
-- expect: ⊤
SELECT CASE WHEN a.n > 0 THEN a END AS k FROM rv.acc a;

-- name: t_stored_case_typed_null :many
-- expect: ⊤
SELECT CASE WHEN a.n > 0 THEN a ELSE NULL::rv.acc END AS k FROM rv.acc a;

-- name: t_stored_coalesce_lit :many
-- expect: NN
SELECT COALESCE(a, '(,,,)') AS k FROM rv.opt o LEFT JOIN rv.acc a ON a.id = o.id;

-- name: t_stored_union_null :many
-- expect: ⊤
SELECT a AS k FROM rv.acc a UNION ALL SELECT NULL;

-- name: t_stored_union_lit :many
-- expect: NN
SELECT a AS k FROM rv.acc a UNION ALL SELECT '(,,,)';

-- name: t_stored_nullif :many
-- expect: ⊤
-- witness: INSERT INTO rv.acc VALUES (1, 'a', NULL, NULL)
SELECT NULLIF(a, ROW(1, 'a', NULL, NULL)::rv.acc) AS k FROM rv.acc a;

-- name: t_stored_except :many
-- expect: NN
SELECT a AS k FROM rv.acc a EXCEPT SELECT ROW(1, 'a', NULL, NULL)::rv.acc;

-- name: t_stored_intersect :many
-- expect: NN
SELECT a AS k FROM rv.acc a INTERSECT SELECT x FROM rv.acc x WHERE x.n > 0;

-- name: t_stored_through_sub :many
-- expect: ⊤
SELECT s.k FROM (SELECT CASE WHEN a.n > 0 THEN a END AS k FROM rv.acc a) s;

-- name: t_stored_greatest_cast :many
-- expect: NN
SELECT GREATEST(a, '(1,b,,)'::rv.acc) AS k FROM rv.acc a;

-- name: t_stored_identity_cast_sub :many
-- expect: NN
SELECT s.v::rv.acc AS k FROM (SELECT a AS v FROM rv.acc a) s;

-- name: t_stored_view_column :many
-- expect: NN
SELECT va.a AS k FROM rv.v_acc va;

-- name: t_stored_coalesce_typed_null :many
-- expect: NN
SELECT COALESCE(va.a, NULL::rv.acc) AS k FROM rv.v_acc va;

-- name: t_stored_text_round_trip :many
-- expect: NN
SELECT CASE WHEN a.n > 0 THEN a ELSE a::text::rv.acc END AS k FROM rv.acc a;

-- name: t_stored_nested_field :many
-- expect: NN
SELECT (x.s).k AS k FROM (SELECT s FROM (SELECT a AS k FROM rv.acc a) s) x;
