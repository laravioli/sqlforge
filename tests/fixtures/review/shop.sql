-- rows and arrays of rows through subqueries, views, set operations, CASE, COALESCE, subscripts

-- name: f_field_reread :many
-- expect: NN
SELECT ((s.t).lead).email FROM (SELECT t FROM shop.teams t) s WHERE ((s.t).lead).email IS NOT NULL;

-- name: f_field_parent :many
-- expect: NN
SELECT (s.t).lead FROM (SELECT t FROM shop.teams t) s WHERE ((s.t).lead).email IS NOT NULL;

-- name: f_field_root :many
-- expect: NN
SELECT s.t FROM (SELECT t FROM shop.teams t) s WHERE ((s.t).lead).email IS NOT NULL;

-- name: f_middle_is_not_null :many
-- expect: NN
SELECT s.t FROM (SELECT t FROM shop.teams t) s WHERE (s.t).lead IS NOT NULL;

-- name: f_middle_not_is_null :many
-- expect: NN
SELECT s.t FROM (SELECT t FROM shop.teams t) s WHERE NOT ((s.t).lead IS NULL);

-- name: f_is_not_null_inside :many
-- expect: NN
SELECT (s.l).email FROM (SELECT t.lead AS l FROM shop.teams t WHERE t.lead IS NOT NULL) s;

-- name: f_cast_field :many
-- expect: NN
SELECT ((u)::shop.users).name FROM shop.users u;

-- name: f_nullif_cast :many
-- expect: NUL
SELECT NULLIF(u, u::shop.users) FROM shop.users u;

-- name: fx_aggregate_field :many
-- expect: ⊤
SELECT array_agg(t.lead) FROM shop.teams t WHERE (t.lead).email IS NOT NULL;

-- name: fx_side_condition :many
-- expect: NN
SELECT t FROM shop.teams t WHERE (SELECT u.id FROM shop.users u WHERE u.id = (t.lead).id) IS NOT NULL;

-- name: fx_lateral_row :many
-- expect: NN
SELECT l.r FROM (SELECT u.id, u.email FROM shop.users u WHERE u.email IS NOT NULL) a, LATERAL (SELECT a AS r) l;

-- name: b_unknown_function_scope :many
-- expect: NN NN
SELECT (s.r).email, quote_ident(s.k) IS NULL FROM (SELECT u AS r, u.name AS k FROM shop.users u WHERE u.email IS NOT NULL) s;

-- name: b_array_sub_function :many
-- expect: NN NN
SELECT ARRAY(SELECT g FROM generate_series(1, 3) AS g), u.id FROM shop.users u;

-- name: b_coalesce_row_first :many
-- expect: ⊥
SELECT s.k FROM (SELECT COALESCE(u, ROW(1, 'a', NULL, NULL)::shop.users) AS k FROM shop.users u) s WHERE s.k IS NULL;

-- name: b_union_records_is_null :many
-- expect: NN
SELECT 1 AS one FROM (SELECT s AS r FROM (SELECT NULL::int AS k) s UNION ALL SELECT s FROM (SELECT NULL AS k) s) x WHERE x.r IS NULL;

-- name: i_where_then_row :many
-- expect: NN
SELECT s.r FROM (SELECT u AS r FROM shop.users u WHERE u.email IS NOT NULL) s;

-- name: i_where_then_aggregate :many
-- expect: ⊤
SELECT array_agg(u) FROM shop.users u WHERE u.email IS NOT NULL;

-- name: i_row_in_where :many
-- expect: NN
SELECT u FROM shop.users u WHERE u.email IS NOT NULL AND u IS NOT NULL;

-- name: n_column :many
-- expect: NN
SELECT t.lead FROM shop.teams t WHERE (t.lead).email IS NOT NULL;

-- name: n_dot_spelling :many
-- expect: NN
SELECT (t).lead FROM shop.teams t WHERE (t.lead).email IS NOT NULL;

-- name: n_dot_spelling_field :many
-- expect: NN
SELECT ((t).lead).email FROM shop.teams t WHERE (t.lead).email IS NOT NULL;

-- name: n_sub_node :many
-- expect: NN
SELECT (s.t).lead FROM (SELECT t FROM shop.teams t) s WHERE (s.t).lead IS NOT NULL;

-- name: n_root :many
-- expect: NN
SELECT s.t FROM (SELECT t FROM shop.teams t) s WHERE ((s.t).lead).email IS NOT NULL;

-- name: n_two_levels :many
-- expect: NN
SELECT (s.w).user_row FROM (SELECT x AS w FROM shop.user_rows x) s;

-- name: f_sub_not_null :many
-- expect: NN NN ⊤
SELECT (w.r).id, (w.r).name, (w.r).email FROM (SELECT s AS r FROM (SELECT u.id, u.name, u.email FROM shop.users u) s) w;

-- name: f_sub_filtered :many
-- expect: NN
SELECT (w.r).email FROM (SELECT s AS r FROM (SELECT u.email FROM shop.users u WHERE u.email IS NOT NULL) s) w;

-- name: f_sub_constants :many
-- expect: NN NUL
SELECT (w.r).k, (w.r).z FROM (SELECT s AS r FROM (SELECT 1 AS k, NULL::int AS z FROM shop.users u) s) w;

-- name: f_sub_aggregates :many
-- expect: NN ⊤
SELECT (w.r).n, (w.r).top FROM (SELECT s AS r FROM (SELECT count(*) AS n, max(u.id) AS top FROM shop.users u) s) w;

-- name: f_sub_expressions :many
-- expect: NN NN ⊤
SELECT (w.r).doubled, (w.r).mail, (w.r).c FROM (SELECT s AS r FROM (SELECT u.id * 2 AS doubled, COALESCE(u.email, 'none') AS mail, CASE WHEN u.email IS NULL THEN 'x' END AS c FROM shop.users u) s) w;

-- name: f_sub_group_by :many
-- expect: NN ⊤
SELECT (w.r).cnt, (w.r).manager_id FROM (SELECT s AS r FROM (SELECT u.manager_id, count(*) AS cnt FROM shop.users u GROUP BY u.manager_id) s) w;

-- name: f_sub_distinct_limit :many
-- expect: NN NN
SELECT (w.r).name, (v.r).id FROM (SELECT s AS r FROM (SELECT DISTINCT u.name FROM shop.users u) s) w, (SELECT s AS r FROM (SELECT u.id FROM shop.users u ORDER BY u.id LIMIT 2) s) v;

-- name: f_sub_inner_join :many
-- expect: NN
SELECT (w.r).mid FROM (SELECT s AS r FROM (SELECT m.id AS mid FROM shop.users u JOIN shop.users m ON m.id = u.manager_id) s) w;

-- name: f_sub_left_join :many
-- expect: ⊤
SELECT (w.r).mid FROM (SELECT s AS r FROM (SELECT m.id AS mid FROM shop.users u LEFT JOIN shop.users m ON m.id = u.manager_id) s) w;

-- name: f_sub_left_join_filtered :many
-- expect: NN
SELECT (w.r).mid FROM (SELECT s AS r FROM (SELECT m.id AS mid FROM shop.users u LEFT JOIN shop.users m ON m.id = u.manager_id WHERE m.id IS NOT NULL) s) w;

-- name: f_cte :many
-- expect: NN ⊤
WITH c AS (SELECT u.id, u.email FROM shop.users u), d AS (SELECT c AS r FROM c) SELECT (d.r).id, (d.r).email FROM d;

-- name: f_cte_twice :many
-- expect: NN NN
WITH c AS (SELECT u.id FROM shop.users u), d AS (SELECT c AS r FROM c) SELECT (a.r).id, (b.r).id FROM d a, d b;

-- name: f_lateral :many
-- expect: NN
SELECT (l.r).id FROM shop.users m, LATERAL (SELECT s AS r FROM (SELECT u.id FROM shop.users u WHERE u.manager_id = m.id) s) l;

-- name: f_left_lateral :many
-- expect: ⊤
SELECT (l.r).id FROM shop.users m LEFT JOIN LATERAL (SELECT s AS r FROM (SELECT u.id FROM shop.users u WHERE u.manager_id = m.id LIMIT 1) s) l ON true;

-- name: f_left_lateral_not_is_null :many
-- expect: NN
SELECT (l.r).id FROM shop.users m LEFT JOIN LATERAL (SELECT s AS r FROM (SELECT u.id FROM shop.users u WHERE u.manager_id = m.id LIMIT 1) s) l ON true WHERE NOT (l.r IS NULL);

-- name: f_view_row :many
-- expect: NN
SELECT (v.r).id FROM (SELECT x AS r FROM shop.user_rows x) v;

-- name: f_view_row_nested :many
-- expect: NN
SELECT ((v.r).user_row).name FROM (SELECT x AS r FROM shop.user_rows x) v;

-- name: f_view_of_view :many
-- expect: NN NN
SELECT (w.view_row).id, ((w.view_row).user_row).name FROM shop.wrapped_rows w;

-- name: f_view_left_join :many
-- expect: NN ⊤
SELECT (s.b).id, ((s.b).boss).name FROM (SELECT b FROM shop.bosses b) s;

-- name: f_view_left_join_filtered :many
-- expect: NN
SELECT ((s.b).boss).name FROM (SELECT b FROM shop.bosses b) s WHERE NOT ((s.b).boss IS NULL);

-- name: f_two_levels :many
-- expect: NN NN
SELECT (w.sub_row).user_row, ((w.sub_row).user_row).name FROM (SELECT s AS sub_row FROM (SELECT u AS user_row FROM shop.users u) s) w;

-- name: f_three_levels :many
-- expect: NN
SELECT (z.q).id FROM (SELECT y AS q FROM (SELECT (w.r).id FROM (SELECT s AS r FROM (SELECT u.id FROM shop.users u) s) w) y) z;

-- name: f_scalar_sub_row :many
-- expect: NN NN
-- witness: INSERT INTO shop.users (id, name) VALUES (1, 'n')
-- note: the WHERE keeps the row only when shop.users has a row, so the first subquery finds one too (same snapshot), whose name is NOT NULL (corrected 2026-12-17, was ⊤ NN)
SELECT ((SELECT u FROM shop.users u LIMIT 1)).name, (q.r).name FROM (SELECT (SELECT u FROM shop.users u LIMIT 1) AS r) q WHERE NOT (q.r IS NULL);

-- name: f_union_rows :many
-- expect: NN
SELECT (y.r).id FROM (SELECT s AS r FROM (SELECT u.id FROM shop.users u) s UNION ALL SELECT s FROM (SELECT m.id FROM shop.users m) s) y;

-- name: f_union_null_branch :many
-- expect: ⊤
SELECT (y.r).id FROM (SELECT s AS r FROM (SELECT u.id FROM shop.users u) s UNION ALL SELECT s FROM (SELECT NULL::int AS id) s) y;

-- name: f_union_nullable_branch :many
-- expect: ⊤
SELECT (y.r).id FROM (SELECT s AS r FROM (SELECT u.id FROM shop.users u) s UNION ALL SELECT s FROM (SELECT m.manager_id AS id FROM shop.users m) s) y;

-- name: f_intersect_rows :many
-- expect: NN
SELECT (y.r).id FROM (SELECT x AS r FROM shop.user_rows x INTERSECT SELECT z FROM shop.user_rows z) y;

-- name: f_case_view_rows :many
-- expect: NN
SELECT (CASE WHEN a.id > b.id THEN a ELSE b END).id FROM shop.user_rows a, shop.user_rows b;

-- name: f_coalesce_view_rows :many
-- expect: NN
SELECT (COALESCE(b, a)).id FROM shop.user_rows a LEFT JOIN shop.user_rows b ON b.id = a.id + 1;

-- name: f_case_null_arm :many
-- expect: ⊤
SELECT (CASE WHEN a.id > 1 THEN a END).id FROM shop.user_rows a;

-- name: f_text_roundtrip :many
-- expect: NN
-- note: a row cast to text and back: its fields are not followed
SELECT ((s.r)::text::shop.users).name FROM (SELECT u AS r FROM shop.users u) s;

-- name: f_lead :many
-- expect: ⊤ ⊤
SELECT (t.lead).name, ((r.team).lead).name FROM shop.teams t, shop.team_rows r;

-- name: f_lead_in_row :many
-- expect: ⊤ ⊤
SELECT (w.r).lead, ((w.r).lead).name FROM (SELECT s AS r FROM (SELECT t.lead FROM shop.teams t) s) w;

-- name: f_padded_row_in_row :many
-- expect: NN NN
SELECT (w.r).boss, ((w.r).boss).name FROM (SELECT s AS r FROM (SELECT m AS boss FROM shop.users u LEFT JOIN shop.users m ON m.id = u.manager_id) s) w WHERE NOT ((w.r).boss IS NULL);

-- name: c_field_and_column :many
-- expect: NN
SELECT (w.r).email FROM (SELECT s AS r, s.email AS e FROM (SELECT u.email FROM shop.users u) s) w WHERE w.e IS NOT NULL;

-- name: c_same_row_twice :many
-- expect: NN
SELECT (w.a).email FROM (SELECT s AS a, s AS b FROM (SELECT u.email FROM shop.users u) s) w WHERE (w.b).email IS NOT NULL;

-- name: c_padded_together :many
-- expect: NN
SELECT ((w.s).boss).name FROM (SELECT x AS s FROM (SELECT m AS boss, m.id AS boss_id FROM shop.users u LEFT JOIN shop.users m ON m.id = u.manager_id) x) w WHERE (w.s).boss_id IS NOT NULL;

-- name: c_row_and_column :many
-- expect: NN
SELECT (w.r).id FROM (SELECT l AS r, l.id AS lid FROM shop.users m LEFT JOIN LATERAL (SELECT u.id FROM shop.users u WHERE u.manager_id = m.id LIMIT 1) l ON true) w WHERE w.lid IS NOT NULL;

-- name: c_field_filter_same_scope :many
-- expect: NN
SELECT (w.r).email FROM (SELECT s AS r FROM (SELECT u.email FROM shop.users u) s) w WHERE (w.r).email IS NOT NULL;

-- name: i_not_is_null :many
-- expect: ⊤
SELECT (w.r).email FROM (SELECT s AS r FROM (SELECT u.id, u.email FROM shop.users u) s) w WHERE NOT (w.r IS NULL);

-- name: i_is_null_never :many
-- expect: ⊥
SELECT (w.r).id FROM (SELECT s AS r FROM (SELECT u.id FROM shop.users u) s) w WHERE w.r IS NULL;

-- name: i_is_not_null :many
-- expect: NN
SELECT (w.r).email FROM (SELECT s AS r FROM (SELECT u.email FROM shop.users u) s) w WHERE w.r IS NOT NULL;

-- name: i_padded_is_null :many
-- expect: NUL
SELECT (l.r).id FROM shop.users m LEFT JOIN LATERAL (SELECT s AS r FROM (SELECT u.id FROM shop.users u WHERE u.manager_id = m.id LIMIT 1) s) l ON true WHERE l.r IS NULL;

-- name: i_all_set_padded :many
-- expect: NUL
SELECT w.r FROM (SELECT s AS r FROM shop.users m LEFT JOIN LATERAL (SELECT c.code, c.n FROM shop.codes c LIMIT 1) s ON true) w WHERE NOT (w.r IS NOT NULL);

-- name: i_view_row_is_null :many
-- expect: ⊥
SELECT (s.r).id FROM (SELECT x AS r FROM shop.user_rows x) s WHERE s.r IS NULL;

-- name: y_agg_elem_field :many
-- expect: NN
SELECT (s.a[1]).id FROM (SELECT array_agg(x) AS a FROM shop.user_rows x) s WHERE NOT (s.a[1] IS NULL);

-- name: y_array_sub_filtered :many
-- expect: NN
SELECT (s.a[1]).email FROM (SELECT ARRAY(SELECT u FROM shop.users u WHERE u.email IS NOT NULL) AS a) s WHERE NOT (s.a[1] IS NULL);

-- name: y_padded_elems :many
-- expect: NN
SELECT (s.a[1]).id FROM (SELECT array_agg(m) AS a FROM shop.users u LEFT JOIN shop.users m ON m.id = u.manager_id) s WHERE NOT (s.a[1] IS NULL);

-- name: y_elem_email :many
-- expect: ⊤
SELECT (s.a[1]).email FROM (SELECT array_agg(u) AS a FROM shop.users u) s WHERE NOT (s.a[1] IS NULL);

-- name: y_elem_maybe :many
-- expect: ⊤
SELECT (s.a[1]).id FROM (SELECT array_agg(x) AS a FROM shop.user_rows x) s;

-- name: z_email :many
-- expect: ⊤ ⊤
SELECT (w.r).email, (w.r).manager_id FROM (SELECT s AS r FROM (SELECT u.email, u.manager_id FROM shop.users u) s) w;

-- name: z_padded_field :many
-- expect: ⊤
SELECT (w.r).boss FROM (SELECT s AS r FROM (SELECT m AS boss FROM shop.users u LEFT JOIN shop.users m ON m.id = u.manager_id) s) w;

-- name: z_padded_item :many
-- expect: NUL
SELECT (l.r).id FROM shop.users m LEFT JOIN (SELECT s AS r FROM (SELECT u.id FROM shop.users u) s) l ON false;

-- name: z_codes_row :many
-- expect: ⊤
SELECT (w.r).code FROM shop.users m LEFT JOIN (SELECT s AS r FROM (SELECT c.code FROM shop.codes c) s) w ON true;

-- name: z_relative_set :many
-- expect: ⊤
SELECT (w.r).c20 FROM shop.users m LEFT JOIN LATERAL (SELECT d12 AS c13 FROM (SELECT u.id AS c11 FROM shop.users u WHERE u.manager_id = m.id LIMIT 1) d12) d16 ON true, LATERAL (SELECT d23 AS r FROM (SELECT (d16.c13).c11 AS c20) d23) w;

-- name: z_relative_set_padded :many
-- expect: NUL
SELECT (w.r).c20 FROM (SELECT d23 AS r FROM (SELECT (x.c13).c11 AS c20 FROM shop.users m LEFT JOIN (SELECT d12 AS c13 FROM (SELECT u.id AS c11 FROM shop.users u) d12) x ON false) d23) w;

-- name: z_scope_where :many
-- expect: NN
SELECT (s.r).email FROM (SELECT u AS r FROM shop.users u WHERE u.email IS NOT NULL) s;

-- name: z_scope_compare :many
-- expect: NN
SELECT (s.r).author_id FROM (SELECT n AS r FROM shop.notes n WHERE n.author_id > 0) s;

-- name: z_scope_join_on :many
-- expect: NN
SELECT (s.r).author_id FROM (SELECT n AS r FROM shop.users u JOIN shop.notes n ON n.author_id = u.id) s;

-- name: z_scope_left_join_is_null :many
-- expect: NN NUL
SELECT s.id, s.r FROM (SELECT u.id, n AS r FROM shop.users u LEFT JOIN shop.notes n ON n.author_id = u.id) s WHERE s.r IS NULL;

-- name: z_scope_left_join_kept :many
-- expect: NN
SELECT (s.r).author_id FROM (SELECT n AS r FROM shop.users u LEFT JOIN shop.notes n ON n.author_id = u.id) s WHERE NOT (s.r IS NULL);

-- name: z_scope_left_join_maybe :many
-- expect: ⊤
SELECT (s.r).author_id FROM (SELECT n AS r FROM shop.users u LEFT JOIN shop.notes n ON n.author_id = u.id) s;

-- name: z_scope_or :many
-- expect: ⊤
SELECT (s.r).email FROM (SELECT u AS r FROM shop.users u WHERE u.email IS NOT NULL OR u.id > 0) s;

-- name: z_scope_other_row :many
-- expect: ⊤
SELECT (s.r).email FROM (SELECT u AS r FROM shop.users u, shop.users v WHERE v.email IS NOT NULL) s;

-- name: z_scope_outer_ref :many
-- expect: NN
SELECT (l.r).email FROM shop.users m, LATERAL (SELECT m AS r WHERE m.email IS NOT NULL) l;

-- name: z_scope_agg :many
-- expect: NN
SELECT (x.a[1]).email FROM (SELECT array_agg(u) AS a FROM shop.users u WHERE u.email IS NOT NULL) x WHERE NOT (x.a[1] IS NULL);

-- name: z_scope_agg_outer :many
-- expect: ⊤
SELECT (l.r).email FROM shop.users o, LATERAL (SELECT o AS r, count(*) AS c FROM shop.notes n WHERE o.email IS NOT NULL) l;

-- name: z_dup_first_null :many
-- expect: ⊤
SELECT (s.r).id FROM (SELECT t AS r FROM (SELECT u.manager_id AS id, u.id AS id FROM shop.users u) t) s;

-- name: z_dup_first_int :many
-- expect: NN
SELECT (s.r).x FROM (SELECT t AS r FROM (SELECT 1 AS x, u AS x FROM shop.users u) t) s;

-- name: z_dup_first_row :many
-- expect: NN
SELECT (s.r).x FROM (SELECT t AS r FROM (SELECT u AS x, 1 AS x FROM shop.users u) t) s;

-- name: z_dup_is_not_null :many
-- expect: ⊤
SELECT s.r FROM (SELECT t AS r FROM shop.users u LEFT JOIN (SELECT id AS k, manager_id AS k FROM shop.users) t ON random() < 0.5) s WHERE NOT (s.r IS NOT NULL);

-- name: z_dup_nested :many
-- expect: ⊤
SELECT ((w.s).r).name FROM (SELECT s FROM (SELECT m AS r, u AS r FROM shop.users u LEFT JOIN shop.users m ON m.id = u.manager_id) s) w;

-- name: p_table_row :many
-- expect: NN
SELECT u FROM shop.users u;

-- name: p_left_join_row :many
-- expect: ⊤
SELECT m FROM shop.users u LEFT JOIN shop.users m ON m.id = u.manager_id;

-- name: p_view_row :many
-- expect: NN
SELECT r FROM shop.user_rows r;

-- name: p_view_column :many
-- expect: NN
SELECT r.user_row FROM shop.user_rows r;

-- name: p_coalesce_rows :many
-- expect: NN
SELECT COALESCE(m, u) FROM shop.users u LEFT JOIN shop.users m ON m.id = u.manager_id;

-- name: p_nullif_rows :many
-- expect: ⊤
SELECT NULLIF(u, m) FROM shop.users u, shop.users m;

-- name: p_greatest_rows :many
-- expect: NN
SELECT GREATEST(u, m) FROM shop.users u, shop.users m;

-- name: p_scalar_sub_row :many
-- expect: ⊤
SELECT (SELECT u FROM shop.users u ORDER BY u.id LIMIT 1);

-- name: p_intersect_rows :many
-- expect: NN
SELECT u FROM shop.users u INTERSECT SELECT m FROM shop.users m;

-- name: p_except_lead :many
-- expect: NN
SELECT u FROM shop.users u EXCEPT SELECT t.lead FROM shop.teams t;

-- name: p_identity_cast :many
-- expect: NN
SELECT (s.r)::shop.users FROM (SELECT u AS r FROM shop.users u) s;

-- name: n_whole_sub :many
-- expect: NN
SELECT s FROM (SELECT u AS user_row, u.id FROM shop.users u) s;

-- name: n_dot_whole :many
-- expect: NN
SELECT (w.sub_row).user_row FROM (SELECT s AS sub_row FROM (SELECT u AS user_row FROM shop.users u) s) w;

-- name: n_depth2 :many
-- expect: NN
SELECT w FROM (SELECT s AS sub_row FROM (SELECT u AS user_row FROM shop.users u) s) w;

-- name: n_depth2_one_dot :many
-- expect: NN
SELECT (x.w_row).sub_row FROM (SELECT w AS w_row FROM (SELECT s AS sub_row FROM (SELECT u AS user_row FROM shop.users u) s) w) x;

-- name: n_cte :many
-- expect: NN
WITH c AS (SELECT u AS user_row FROM shop.users u) SELECT c FROM c;

-- name: n_cte_dot :many
-- expect: NN
WITH c AS (SELECT u AS user_row FROM shop.users u), d AS (SELECT c AS c_row FROM c) SELECT (d.c_row).user_row FROM d;

-- name: n_view_row_dot :many
-- expect: NN
SELECT (s.r).user_row FROM (SELECT r FROM shop.user_rows r) s;

-- name: n_team_row_lead :many
-- expect: ⊤
SELECT (r.team).lead FROM shop.team_rows r;

-- name: n_lateral :many
-- expect: NN
SELECT l FROM shop.users m, LATERAL (SELECT u AS user_row FROM shop.users u WHERE u.manager_id = m.id LIMIT 1) l;

-- name: n_left_lateral :many
-- expect: ⊤
SELECT (l.r).user_row FROM shop.users m LEFT JOIN LATERAL (SELECT s AS r FROM (SELECT u AS user_row FROM shop.users u) s WHERE (s.user_row).manager_id = m.id LIMIT 1) l ON true;

-- name: n_union :many
-- expect: NN
SELECT y.r FROM (SELECT s AS r FROM (SELECT u AS user_row FROM shop.users u) s UNION ALL SELECT s FROM (SELECT m AS user_row FROM shop.users m) s) y;

-- name: n_union_mixed :many
-- expect: NN
SELECT y.r FROM (SELECT s AS r FROM (SELECT u AS user_row FROM shop.users u) s UNION ALL SELECT s FROM (SELECT t.lead AS user_row FROM shop.teams t) s) y;

-- name: n_case :many
-- expect: NN
SELECT CASE WHEN s.id > 1 THEN s ELSE s END FROM (SELECT u AS user_row, u.id FROM shop.users u) s;

-- name: n_coalesce :many
-- expect: NN
SELECT COALESCE(s.r, s.r) FROM (SELECT x AS r FROM (SELECT u AS user_row FROM shop.users u) x) s;

-- name: n_scalar_sub :many
-- expect: ⊤
SELECT (SELECT s FROM (SELECT u AS user_row FROM shop.users u) s LIMIT 1);

-- name: n_two_fields :many
-- expect: NN
SELECT s FROM (SELECT m AS boss, u AS worker FROM shop.users u JOIN shop.users m ON m.id = u.manager_id) s;

-- name: n_padded_field :many
-- expect: NN
SELECT s FROM (SELECT m AS boss, u AS worker FROM shop.users u LEFT JOIN shop.users m ON m.id = u.manager_id) s;

-- name: n_mixed_field :many
-- expect: NN
SELECT s FROM (SELECT t.lead AS boss, u AS worker FROM shop.users u, shop.teams t) s;

-- name: n_text_roundtrip :many
-- expect: NN
SELECT (s.r)::text::shop.users FROM (SELECT u AS r FROM shop.users u) s;

-- name: n_pair_view :many
-- expect: NN
SELECT p.p FROM shop.pairs p;

-- name: n_pair_field :many
-- expect: NN
SELECT (p.p).first FROM shop.pairs p;

-- name: r_nested_not_is_null :many
-- expect: NN
SELECT ((w.sub_row).user_row).name FROM (SELECT s AS sub_row FROM (SELECT u AS user_row FROM shop.users u) s) w WHERE NOT ((w.sub_row).user_row IS NULL);

-- name: r_nested_is_not_null :many
-- expect: NN
SELECT ((w.sub_row).user_row).name FROM (SELECT s AS sub_row FROM (SELECT u AS user_row FROM shop.users u) s) w WHERE (w.sub_row).user_row IS NOT NULL;

-- name: r_nested_plain :many
-- expect: NN
SELECT ((w.sub_row).user_row).name FROM (SELECT s AS sub_row FROM (SELECT u AS user_row FROM shop.users u) s) w;

-- name: r_nested_email :many
-- expect: ⊤
SELECT ((w.sub_row).user_row).email FROM (SELECT s AS sub_row FROM (SELECT u AS user_row FROM shop.users u) s) w WHERE NOT ((w.sub_row).user_row IS NULL);

-- name: r_nested_cte :many
-- expect: NN
WITH c AS (SELECT u AS user_row FROM shop.users u), d AS (SELECT c AS c_row FROM c) SELECT ((d.c_row).user_row).name FROM d WHERE NOT ((d.c_row).user_row IS NULL);

-- name: r_nested_is_null :many
-- expect: NUL
SELECT ((w.sub_row).user_row).id FROM (SELECT s AS sub_row FROM shop.users x LEFT JOIN LATERAL (SELECT u AS user_row FROM shop.users u WHERE u.manager_id = x.id LIMIT 1) s ON true) w WHERE (w.sub_row).user_row IS NULL;

-- name: r_nested_is_null_never :many
-- expect: ⊥
SELECT ((w.sub_row).user_row).id FROM (SELECT s AS sub_row FROM (SELECT u AS user_row FROM shop.users u) s) w WHERE (w.sub_row).user_row IS NULL;

-- name: r_view_column_name :many
-- expect: NN
SELECT (r.user_row).name FROM shop.user_rows r;

-- name: r_view_row_name :many
-- expect: NN
SELECT ((s.r).user_row).name FROM (SELECT r FROM shop.user_rows r) s;

-- name: r_elem_name :many
-- expect: ⊤
SELECT (s.a[1]).name FROM (SELECT array_agg(u) AS a FROM shop.users u) s;

-- name: r_elem_not_is_null :many
-- expect: NN
SELECT (s.a[1]).name FROM (SELECT array_agg(u) AS a FROM shop.users u) s WHERE NOT (s.a[1] IS NULL);

-- name: r_elem_codes :many
-- expect: NUL
SELECT s.a[1] FROM (SELECT array_agg(c) AS a FROM shop.codes c) s WHERE NOT (s.a[1] IS NOT NULL);

-- name: r_lead_not_is_null :many
-- expect: ⊤
SELECT (t.lead).name FROM shop.teams t WHERE NOT (t.lead IS NULL);

-- name: r_subscript_filter :many
-- expect: NN NN
SELECT t.members[1] IS NULL, (t.members[1]).id FROM shop.teams t WHERE t.members[1] IS NOT NULL;

-- name: a_agg :many
-- expect: ⊤
SELECT array_agg(u) FROM shop.users u;

-- name: a_agg_group :many
-- expect: NN
SELECT array_agg(u) FROM shop.users u GROUP BY u.manager_id;

-- name: a_agg_order :many
-- expect: ⊤
SELECT array_agg(u ORDER BY u.id) FROM shop.users u;

-- name: a_agg_distinct :many
-- expect: ⊤
SELECT array_agg(DISTINCT u) FROM shop.users u;

-- name: a_agg_filter :many
-- expect: ⊤
SELECT array_agg(u) FILTER (WHERE u.email IS NOT NULL) FROM shop.users u;

-- name: a_agg_star :many
-- expect: ⊤
SELECT array_agg(u.*) FROM shop.users u;

-- name: a_agg_left :many
-- expect: ⊤
SELECT array_agg(m) FROM shop.users u LEFT JOIN shop.users m ON m.id = u.manager_id;

-- name: a_coalesce_empty :many
-- expect: NN
SELECT COALESCE(array_agg(u), '{}') FROM shop.users u;

-- name: a_coalesce_empty_cast :many
-- expect: NN
SELECT COALESCE(array_agg(u) FILTER (WHERE u.id > 1), '{}'::shop.users[]) FROM shop.users u;

-- name: a_coalesce_array_empty :many
-- expect: NN
SELECT COALESCE(array_agg(u), ARRAY[]::shop.users[]) FROM shop.users u;

-- name: a_coalesce_literal :many
-- expect: NN
SELECT COALESCE(array_agg(u), '{"(1,,,)"}') FROM shop.users u;

-- name: a_case_empty :many
-- expect: NN
SELECT CASE WHEN count(*) > 0 THEN array_agg(u) ELSE '{}' END FROM shop.users u;

-- name: a_array_sub :many
-- expect: NN
SELECT ARRAY(SELECT u FROM shop.users u);

-- name: a_array_sub_corr :many
-- expect: NN NN
SELECT m.id, ARRAY(SELECT u FROM shop.users u WHERE u.manager_id = m.id ORDER BY u.id) FROM shop.users m;

-- name: a_array_sub_lead :many
-- expect: NN
SELECT ARRAY(SELECT t.lead FROM shop.teams t);

-- name: a_array_ctor :many
-- expect: NN
SELECT ARRAY[u, m] FROM shop.users u JOIN shop.users m ON m.id = u.manager_id;

-- name: a_array_ctor_null :many
-- expect: NN
SELECT ARRAY[u, NULL] FROM shop.users u;

-- name: a_array_ctor_lead :many
-- expect: NN
SELECT ARRAY[u, t.lead] FROM shop.users u, shop.teams t;

-- name: a_array_2d :many
-- expect: NN
SELECT ARRAY[ARRAY[u]] FROM shop.users u;

-- name: a_subscript :many
-- expect: ⊤
SELECT (array_agg(u ORDER BY u.id))[1] FROM shop.users u;

-- name: a_subscript_col :many
-- expect: ⊤
SELECT s.a[2] FROM (SELECT array_agg(u) AS a FROM shop.users u) s;

-- name: a_slice :many
-- expect: ⊤
SELECT s.a[1:2] FROM (SELECT array_agg(u) AS a FROM shop.users u) s;

-- name: a_table_array :many
-- expect: ⊤
SELECT t.members FROM shop.teams t;

-- name: a_table_array_elem :many
-- expect: ⊤
SELECT t.members[1] FROM shop.teams t;

-- name: a_view_array :many
-- expect: ⊤
SELECT l.everyone FROM shop.user_lists l;

-- name: a_view_array_row :many
-- expect: NN
SELECT l FROM shop.user_lists l;

-- name: a_view_array_elem :many
-- expect: ⊤
SELECT l.everyone[1] FROM shop.user_lists l;

-- name: a_rows_in_array :many
-- expect: ⊤
SELECT array_agg(s) FROM (SELECT u AS user_row FROM shop.users u) s;

-- name: a_array_in_row :many
-- expect: NN
SELECT s FROM (SELECT array_agg(u) AS everyone FROM shop.users u) s;

-- name: a_array_in_row_dot :many
-- expect: ⊤
SELECT (w.r).everyone FROM (SELECT s AS r FROM (SELECT array_agg(u) AS everyone FROM shop.users u) s) w;

-- name: a_union_arrays :many
-- expect: ⊤
SELECT array_agg(u) FROM shop.users u UNION ALL SELECT ARRAY(SELECT m FROM shop.users m);

-- name: a_union_members :many
-- expect: ⊤
SELECT array_agg(u) FROM shop.users u UNION ALL SELECT t.members FROM shop.teams t;

-- name: a_cte_elem :many
-- expect: ⊤
WITH c AS (SELECT array_agg(u) AS a FROM shop.users u) SELECT c.a[1] FROM c;

-- name: a_nullif :many
-- expect: ⊤
SELECT NULLIF(array_agg(u), '{}') FROM shop.users u;

-- name: a_greatest :many
-- expect: NN
SELECT GREATEST(ARRAY[u], ARRAY[m]) FROM shop.users u, shop.users m;

-- name: a_scalar_sub :many
-- expect: ⊤
SELECT (SELECT array_agg(u) FROM shop.users u);

-- name: a_view_rows :many
-- expect: ⊤
SELECT array_agg(r) FROM shop.user_rows r;

-- name: a_view_field :many
-- expect: ⊤
SELECT array_agg(r.user_row) FROM shop.user_rows r;

-- name: a_leads :many
-- expect: ⊤
SELECT array_agg(t.lead) FROM shop.teams t;

-- name: a_case_leads :many
-- expect: ⊤
SELECT array_agg(CASE WHEN u.id > 1 THEN u ELSE t.lead END) FROM shop.users u, shop.teams t;

-- name: a_cast_same :many
-- expect: ⊤
SELECT array_agg(u)::shop.users[] FROM shop.users u;

-- name: a_text_roundtrip :many
-- expect: ⊤
SELECT array_agg(u)::text::shop.users[] FROM shop.users u;

-- name: a_unnest :many
-- expect: NN
SELECT unnest(s.a) FROM (SELECT array_agg(u) AS a FROM shop.users u) s;

-- name: x_lead :many
-- expect: ⊤
SELECT t.lead FROM shop.teams t;

-- name: x_leads_view :many
-- expect: ⊤
SELECT l.lead FROM shop.leads l;

-- name: x_row_literal :many
-- expect: NN
SELECT ROW(1, NULL, NULL, NULL)::shop.users;

-- name: x_text_literal :many
-- expect: NN
SELECT '(1,,,)'::shop.users;

-- name: x_union_lead :many
-- expect: ⊤
SELECT u FROM shop.users u UNION ALL SELECT t.lead FROM shop.teams t;

-- name: x_case_literal :many
-- expect: NN
SELECT CASE WHEN u.id > 1 THEN u ELSE '(1,,,)'::shop.users END FROM shop.users u;

-- name: x_coalesce_lead :many
-- expect: NN
SELECT COALESCE(t.lead, u) FROM shop.teams t, shop.users u;

-- name: x_populate :many
-- expect: NN
-- note: jsonb_populate_record: no rule
SELECT jsonb_populate_record(NULL::shop.users, '{"id": 1}');

-- name: x_team_members :many
-- expect: ⊤
SELECT (r.team).members FROM shop.team_rows r;

-- name: x_members_in_row :many
-- expect: NN
SELECT s FROM (SELECT t.members AS m FROM shop.teams t) s;

-- name: v_two_uses :many
-- expect: NN NN
SELECT a.user_row, b.user_row FROM shop.user_rows a, shop.user_rows b;

-- name: v_coalesce_first :many
-- expect: NN
SELECT COALESCE(a.user_row, b.user_row) FROM shop.user_rows a, shop.user_rows b;

-- name: v_shared_column :many
-- expect: NN
SELECT m.user_row FROM shop.user_mails m WHERE m.email IS NOT NULL;

-- name: v_read_field :many
-- expect: NN
SELECT r.user_row FROM shop.user_rows r WHERE (r.user_row).email IS NOT NULL;

-- name: v_view_where :many
-- expect: NN NN
SELECT a.user_row, b.user_row FROM shop.mailed_rows a, shop.mailed_rows b;

-- name: m_cte_twice :many
-- expect: NN NN
WITH c AS (SELECT u AS r FROM shop.users u) SELECT a.r, b.r FROM c a, c b;

-- name: m_cte_read_field :many
-- expect: NN
WITH c AS (SELECT u AS r FROM shop.users u) SELECT b.r FROM c a, c b WHERE (b.r).email IS NOT NULL;

-- name: m_cte_shared_column :many
-- expect: NN
WITH c AS (SELECT u AS r, u.email AS e FROM shop.users u) SELECT b.r FROM c a, c b WHERE b.e IS NOT NULL;

-- name: m_cte_union_branch :many
-- expect: NN
WITH c AS (SELECT u AS r, 1 AS k FROM shop.users u UNION ALL SELECT ROW(1, 'x', NULL, NULL)::shop.users, NULL FROM shop.codes) SELECT b.r FROM c a, c b WHERE b.k IS NOT NULL;

-- name: m_cte_same_row_twice :many
-- expect: NN
WITH c AS (SELECT u AS r, u AS s FROM shop.users u) SELECT b.r FROM c a, c b WHERE (b.s).email IS NOT NULL;

-- name: m_cte_two_formulas :many
-- expect: NN
WITH c AS (SELECT s AS r FROM (SELECT u.id, u.email AS name, CASE WHEN u.email IS NOT NULL THEN u.manager_id END AS mail FROM shop.users u) s) SELECT b.r FROM c a, c b WHERE (b.r).mail IS NOT NULL;

-- name: m_cte_first_use :many
-- expect: NN
WITH c AS (SELECT s AS r FROM (SELECT u.id, u.email AS name, CASE WHEN u.email IS NOT NULL THEN u.manager_id END AS mail FROM shop.users u) s) SELECT c.r FROM c WHERE (c.r).mail IS NOT NULL;
