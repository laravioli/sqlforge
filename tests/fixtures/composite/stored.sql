-- which values are rows of a table (their NOT NULL columns set)

-- name: whole_row :many
SELECT u FROM fz.acct u;

-- name: through_subquery :many
SELECT s.u FROM (SELECT u FROM fz.acct u) s;

-- name: through_cte :many
WITH c AS (SELECT u FROM fz.acct u) SELECT c.u FROM c;

-- name: padded :many
SELECT u FROM pz.t t LEFT JOIN fz.acct u ON false;

-- name: union_same :many
SELECT u FROM fz.acct u UNION ALL SELECT v FROM fz.acct v;

-- name: union_cast :many
SELECT u FROM fz.acct u UNION ALL SELECT ROW(1, 'a', NULL, NULL)::fz.acct;

-- name: union_null_left :many
SELECT NULL::fz.acct AS u UNION ALL SELECT v FROM fz.acct v;

-- name: identity_cast :many
SELECT u::fz.acct FROM fz.acct u;

-- name: row_cast :many
SELECT ROW(1, 'a', NULL, NULL)::fz.acct;

-- name: text_round_trip :many
SELECT u::text::fz.acct FROM fz.acct u;

-- name: to_text :many
SELECT u::text FROM fz.acct u;

-- name: composite_column :many
SELECT u.r FROM pz.u u;

-- name: other_table :many
SELECT t FROM pz.t t;

-- name: scalar_subquery :many
SELECT (SELECT u FROM fz.acct u LIMIT 1);

-- name: coalesce_rows :many
SELECT COALESCE(u, v) FROM fz.acct u, fz.acct v;

-- name: view_row :many
SELECT v FROM pz.vt v;

-- name: two_tables :many
SELECT u, t FROM fz.acct u, pz.t t;

-- name: field_of_stored :many
SELECT (s.u).name FROM (SELECT u FROM fz.acct u) s;

-- name: view_whole_row :many
SELECT v.u, v.id FROM pz.v_rows v;

-- name: view_twice :many
SELECT a.u, b.u FROM pz.v_rows a, pz.v_rows b;

-- name: view_array :many
SELECT w.us FROM pz.v_rows2 w;

-- name: case_then_row :many
SELECT CASE WHEN u.id > 1 THEN u END FROM fz.acct u;

-- name: coalesce_null :many
SELECT COALESCE(u, NULL) FROM fz.acct u;

-- name: coalesce_lit :many
SELECT COALESCE(u, '(1,a,,)') FROM fz.acct u;

-- name: array_agg_rows :many
SELECT array_agg(u) FROM fz.acct u;

-- name: array_agg_distinct :many
SELECT array_agg(DISTINCT u ORDER BY u) FROM fz.acct u;

-- name: array_agg_star :many
SELECT array_agg(u.*) AS a FROM fz.acct u;

-- name: array_agg_filter :many
SELECT array_agg(u) FILTER (WHERE u.id > 1) FROM fz.acct u;

-- name: array_ctor :many
SELECT ARRAY[u, v] FROM fz.acct u, fz.acct v;

-- name: array_ctor_mixed :many
SELECT ARRAY[u, ROW(1, 'a', NULL, NULL)::fz.acct] FROM fz.acct u;

-- name: array_sub :many
SELECT ARRAY(SELECT u FROM fz.acct u);

-- name: array_elem :many
SELECT (array_agg(u))[1] FROM fz.acct u;

-- name: array_slice :many
SELECT (array_agg(u))[1:2] FROM fz.acct u;

-- name: star_cast :many
SELECT u.*::fz.acct FROM fz.acct u;

-- name: subquery_record_field :many
SELECT (x.s).u FROM (SELECT s FROM (SELECT u FROM fz.acct u) s) x;

-- name: union_composite :many
SELECT u FROM fz.acct u UNION ALL SELECT ROW(NULL, NULL, NULL, NULL)::fz.acct;

-- name: union_array :many
SELECT array_agg(u) FROM fz.acct u UNION ALL SELECT ARRAY[ROW(NULL, NULL, NULL, NULL)::fz.acct];

-- name: union_record_field :many
SELECT (x.s).u FROM (SELECT s FROM (SELECT u FROM fz.acct u) s UNION ALL SELECT s FROM (SELECT ROW(NULL, NULL, NULL, NULL)::fz.acct AS u) s) x;

-- name: view_text_isnull :many
SELECT v.t FROM pz.v_text v WHERE v.t IS NULL;

-- name: view_text_value :many
SELECT v.t IS NULL AS p, v.t FROM pz.v_text v;

-- name: derived_text_isnull :many
SELECT x.t FROM (SELECT u::text AS t FROM fz.acct u) x WHERE x.t IS NULL;

-- name: array_star :many
SELECT ARRAY[u.*] AS a, u.id FROM fz.acct u;

-- name: array_agg_star_2 :many
SELECT array_agg(u.*) AS a FROM fz.acct u;

-- name: cast_star_text :many
SELECT u.*::text AS a, u.id FROM fz.acct u;

-- name: coalesce_star :many
SELECT COALESCE(u.*, NULL) AS a, u.id FROM fz.acct u;

-- name: row_star :many
SELECT ROW(u.*) IS NULL AS a, u.id FROM fz.acct u;

-- name: func_star :many
SELECT row_to_json(u.*) AS a, u.id FROM fz.acct u;

-- name: outer_star_cast :many
SELECT (SELECT u.*::text) AS a, u.id FROM fz.acct u;

-- name: array_sub_func :many
SELECT ARRAY(SELECT g FROM generate_series(1, 3) g) AS a, u.id FROM fz.acct u;

-- name: array_item_sub_func :many
SELECT ARRAY[(SELECT g FROM generate_series(1, 3) g LIMIT 1)] AS a, u.id FROM fz.acct u;

-- name: bracket_sub_func :many
SELECT (ARRAY(SELECT g FROM generate_series(1, 2) g))[1] AS a, u.id FROM fz.acct u;

-- name: array_agg_sub_func :many
SELECT array_agg((SELECT g FROM generate_series(1, 2) g LIMIT 1)) AS a FROM fz.acct u;

-- name: filter_agg_sub_func :many
SELECT array_agg((SELECT g FROM generate_series(1, 2) g LIMIT 1)) FILTER (WHERE u.id > 1) AS a FROM fz.acct u;

-- name: array_values_sub :many
SELECT ARRAY(SELECT v.x FROM (VALUES (1), (2)) v(x)) AS a, u.id FROM fz.acct u;

-- name: row1_eq_sub :many
SELECT ROW(t.a) = (SELECT u.id FROM pz.u u ORDER BY u.id LIMIT 1) AS p FROM pz.t t WHERE t.a IS NULL;
