-- row comparisons, IN and ANY with records

-- name: g_text_in :many
-- expect: NN
SELECT ROW(t.a, t.s)::text IN (ROW(t.a, t.s)::text) AS p FROM pz.t t;

-- name: g_text_any_sub :many
-- expect: NN
SELECT ROW(t.a, t.s)::text = ANY (SELECT u.s FROM pz.u u WHERE u.s IS NOT NULL) AS p FROM pz.t t;

-- name: g_comp_in_still_guarded :many
-- expect: ⊤
-- note: both sides are ROWs: IN compares field by field
SELECT ROW(t.a, t.s)::pz.pr IN (ROW(t.a, t.s)) AS p FROM pz.t t;

-- name: g_record_any_sub_still_guarded :many
-- expect: ⊤
-- note: the ROW on the left is compared field by field with the subquery's columns
SELECT ROW(t.a, t.s)::record = ANY (SELECT u.a, u.s FROM pz.u u) AS p FROM pz.t t;

-- name: s_arith_outer :many
-- expect: NUL
SELECT x.k FROM (SELECT t.a + 1 AS k FROM pz.t t) x WHERE x.k IS NULL;

-- name: s_bool_outer :many
-- expect: NUL
SELECT x.k FROM (SELECT t.a > t.b AS k FROM pz.t t) x WHERE x.k IS NULL;

-- name: s_concat_isnull :many
-- expect: NUL
SELECT t.s FROM pz.t t WHERE (t.s || 'x') IS NULL;

-- name: s_concat_outer :many
-- expect: NUL
SELECT x.k FROM (SELECT t.s || t.s2 AS k FROM pz.t t) x WHERE x.k IS NULL;

-- name: s_const_union_outer :many
-- expect: NUL
SELECT x.k FROM (SELECT 1 AS k UNION ALL SELECT t.a FROM pz.t t) x WHERE x.k IS NULL;

-- name: s_strlit_union_comp_outer :many
-- expect: ⊤
-- note: t.r IS NULL holds on NULL and on ROW(NULL, NULL), a value
SELECT x.k FROM (SELECT '(,)' AS k UNION ALL SELECT t.r FROM pz.t t) x WHERE x.k IS NULL;

-- name: b_coalesce_isnull :many
-- expect: NUL NUL
SELECT t.a, t.b FROM pz.t t WHERE COALESCE(t.a, t.b) IS NULL;

-- name: b_coalesce_const_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE COALESCE(t.a, NULL) IS NULL;

-- name: b_case_isnull :many
-- expect: NUL
SELECT t.a FROM pz.t t WHERE t.f AND (CASE WHEN t.f THEN t.a END) IS NULL;

-- name: b_greatest_isnull :many
-- expect: NUL NUL
SELECT t.a, t.b FROM pz.t t WHERE GREATEST(t.a, t.b) IS NULL;

-- name: b_nullif_isnull :many
-- expect: ⊤
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, a) VALUES (1, 1, 'x', true, ROW(1, 'a'), 7)
-- note: NULLIF(t.a, 7) is NULL on t.a = 7 too
SELECT t.a FROM pz.t t WHERE NULLIF(t.a, 7) IS NULL;

-- name: b_coalesce_comp_isnull :many
-- expect: ⊤
SELECT t.r FROM pz.t t WHERE COALESCE(t.r, t.rn) IS NULL;

-- name: b_case_lit_comp_isnull :many
-- expect: NN
-- note: with t.a not NULL, only the '(,)' branch IS NULL: t.f is true
SELECT t.f FROM pz.t t WHERE t.a IS NOT NULL AND (CASE WHEN t.f THEN '(,)' ELSE ROW(t.a, t.s)::pz.pr END) IS NULL;

-- name: b_coalesce_null_lit :many
-- expect: ⊤
SELECT x.v FROM (SELECT COALESCE(NULL, t.r) AS v FROM pz.t t) x WHERE x.v IS NULL;

-- name: q_sub_outer :many
-- expect: NUL
SELECT x.v FROM (SELECT (SELECT max(u.a) FROM pz.u u) AS v FROM pz.t t) x WHERE x.v IS NULL;

-- name: q_sub_comp_outer :many
-- expect: ⊤
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'a')); INSERT INTO pz.u (id, r) VALUES (1, ROW(NULL, NULL))
-- note: the subquery's row may be ROW(NULL, NULL), which IS NULL
SELECT x.v FROM (SELECT (SELECT u.r FROM pz.u u ORDER BY u.id LIMIT 1) AS v FROM pz.t t) x WHERE x.v IS NULL;

-- name: q_row_sub_eq :many
-- expect: ⊤
SELECT ROW(t.a, t.s) = (SELECT u.a, u.s FROM pz.u u ORDER BY u.id LIMIT 1) AS p FROM pz.t t;

-- name: e_col_both :many
-- expect: ⊥
SELECT t.r FROM pz.t t WHERE t.r IS NULL AND t.r IS NOT NULL;

-- name: e_col_field :many
-- expect: NUL
SELECT (t.r).x FROM pz.t t WHERE t.r IS NULL;

-- name: e_nn_col_field :many
-- expect: NUL
SELECT (t.rn).y FROM pz.t t WHERE t.rn IS NULL;

-- name: e_empty_both :many
-- expect: NN
-- note: a row without fields IS NULL and IS NOT NULL at once
SELECT t.id FROM pz.t t WHERE ROW()::pz.empty IS NULL AND ROW()::pz.empty IS NOT NULL;

-- name: e_unknown_shape_both :many
-- expect: ⊥
SELECT t.id FROM pz.t t WHERE upper(t.s) IS NULL AND upper(t.s) IS NOT NULL;

-- name: p_param_eq_and_isnull :many
-- expect: ⊥
SELECT t.a FROM pz.t t WHERE t.a = :p1 AND :p1 IS NULL;

-- name: p_param_comp_isnull :many
-- expect: NN
SELECT t.id FROM pz.t t WHERE :p1::pz.pr IS NULL;
