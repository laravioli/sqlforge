-- a boolean keeps its truth wherever its value goes (findings H.86): a test or a comparison
-- computed in a subquery, a WITH query or a view, filtered outside it; the arms of a UNION,
-- of CASE and COALESCE; a grouped column, a row's field, a cast. Then what must stay apart:
-- two rows, two truths

-- name: test_of_a_subquery :many
-- expect: NN
SELECT s.a FROM (SELECT t.a, t.a IS NOT NULL AS has_a FROM pz.t t) s WHERE s.has_a;

-- name: test_of_a_subquery_is_false :many
-- expect: NN
SELECT s.a FROM (SELECT t.a, t.a IS NULL AS no_a FROM pz.t t) s WHERE s.no_a IS FALSE;

-- name: test_of_a_with_query :many
-- expect: NN
WITH s AS (SELECT t.a, t.a IS NULL AS no_a FROM pz.t t) SELECT s.a FROM s WHERE NOT s.no_a;

-- name: test_of_a_view :many
-- expect: NN
SELECT v.a FROM truths.flags v WHERE v.has_a;

-- name: column_of_a_view :many
-- expect: NN
-- note: the view's one is 1 when its f is true
SELECT v.one FROM truths.flags v WHERE v.f;

-- name: column_of_a_subquery :many
-- expect: NN
SELECT s.one FROM (SELECT t.f, CASE WHEN t.f THEN 1 END AS one FROM pz.t t) s WHERE s.f;

-- name: outer_column_in_a_sublink :many
-- expect: ⊥
-- note: t.f is true on the row kept, whichever query reads it
SELECT t.id FROM pz.t t WHERE t.f AND EXISTS (SELECT 1 FROM pz.u u WHERE NOT t.f);

-- name: grouped_column :many
-- expect: NN NN
-- note: the grouped f is the f the WHERE kept
SELECT t.f, CASE WHEN t.f THEN 1 END AS one FROM pz.t t WHERE t.f GROUP BY t.f;

-- name: union_of_tests :many
-- expect: NN
SELECT s.a
FROM (SELECT t.a, t.a IS NOT NULL AS ok FROM pz.t t
      UNION ALL SELECT u.a, u.a > 0 FROM pz.u u) s
WHERE s.ok;

-- name: union_of_a_test_and_a_column :many
-- expect: NN
SELECT s.a
FROM (SELECT t.a, t.a IS NOT NULL AS ok FROM pz.t t UNION ALL SELECT 0, u.f FROM pz.u u) s
WHERE s.ok;

-- name: union_told_apart_by_a_constant :many
-- expect: NN
-- note: mine is true in the first arm only
SELECT s.id
FROM (SELECT t.id, true AS mine FROM pz.t t UNION ALL SELECT u.a, false FROM pz.u u) s
WHERE s.mine;

-- name: values_told_apart_by_a_constant :many
-- expect: NN
SELECT v.x FROM (VALUES (1, true), (NULL, false)) v (x, ok) WHERE v.ok;

-- name: case_arms_of_a_subquery :many
-- expect: NN
SELECT s.a
FROM (SELECT t.a, CASE WHEN t.c > 0 THEN t.a > 0 ELSE false END AS ok FROM pz.t t) s
WHERE s.ok;

-- name: case_without_else :many
-- expect: NN
-- note: no arm taken is NULL, which a filter drops
SELECT s.a FROM (SELECT t.a, CASE WHEN t.c > 0 THEN t.a > 0 END AS ok FROM pz.t t) s
WHERE s.ok;

-- name: coalesce_of_a_subquery :many
-- expect: NN
SELECT s.f FROM (SELECT t.f, COALESCE(t.f, false) AS ok FROM pz.t t) s WHERE s.ok;

-- name: nullif_of_a_test :many
-- expect: NN
-- note: NULLIF gives its left side or NULL: true only when a isn't NULL
SELECT t.a FROM pz.t t WHERE NULLIF(t.a IS NOT NULL, t.f);

-- name: scalar_subquery_of_a_test :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE (SELECT t.a IS NOT NULL);

-- name: field_of_a_row :many
-- expect: NN
SELECT s.a FROM (SELECT t.a, ROW(t.a IS NOT NULL, 1) AS r FROM pz.t t) s WHERE (s.r).f1;

-- name: cast_to_a_domain :many
-- expect: NN
SELECT t.a FROM pz.t t WHERE (t.a IS NOT NULL)::truths.flag;

-- name: cast_to_a_not_null_domain :many
-- expect: NN NN
-- note: the cast raises on a NULL: a row that comes back holds true or false
-- witness: INSERT INTO pz.t (id, a, c, s2, f, g, rn) VALUES (1, 1, 1, 'x', true, true, ROW(1, 'y'))
SELECT t.f::truths.nnflag AS f, CASE WHEN t.f::truths.nnflag THEN 1 ELSE 0 END AS one FROM pz.t t;

-- name: two_rows_of_a_table :many
-- expect: NN
SELECT x.id FROM pz.t x, pz.t y WHERE x.g AND NOT y.g;

-- name: two_rows_of_a_with_query :many
-- expect: NN
-- note: two readings of one WITH query are two rows of it, with a truth each
WITH s AS (SELECT t.id, t.g, t.a IS NULL AS no_a FROM pz.t t)
SELECT x.id FROM s x, s y WHERE x.g AND NOT y.g AND x.no_a AND NOT y.no_a;

-- name: two_rows_of_a_view :many
-- expect: NN
SELECT x.id FROM truths.flags x, truths.flags y WHERE x.has_a AND NOT y.has_a AND x.f AND NOT y.f;

-- name: two_arms_of_a_union :many
-- expect: NN
-- note: the arms' booleans are two columns: an id of the first arm, f false; of the second,
-- f true
SELECT s.id
FROM (SELECT t.id, 1 AS arm, t.f FROM pz.t t UNION ALL SELECT u.id, 2, u.f FROM pz.u u) s
WHERE CASE s.arm WHEN 1 THEN NOT s.f ELSE s.f END;

-- name: truth_of_a_padded_row :many
-- expect: ⊤
-- note: the test is never NULL in its subquery; on a row the LEFT JOIN pads, it is
SELECT s.has_a
FROM pz.t t LEFT JOIN (SELECT u.id, u.a IS NOT NULL AS has_a FROM pz.u u) s ON s.id = t.id
WHERE s.has_a IS NOT TRUE;

-- name: case_of_a_padded_row :many
-- expect: ⊤
-- note: on a padded row neither has_a nor NOT has_a is true
SELECT CASE WHEN s.has_a THEN 1 WHEN NOT s.has_a THEN 2 END AS r
FROM pz.t t LEFT JOIN (SELECT u.id, u.a IS NOT NULL AS has_a FROM pz.u u) s ON s.id = t.id;
