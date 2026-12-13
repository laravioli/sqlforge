-- the bugs of the review, fixed

-- name: b1_union_literal_first :many
-- expect: NN
SELECT sub.pair FROM (SELECT '(,)' AS pair UNION ALL SELECT ROW(1, 'a')::ext.pair) sub WHERE sub.pair IS NULL;

-- name: b1_union_null_first :many
-- expect: ⊤
SELECT sub.pair FROM (SELECT NULL AS pair UNION ALL SELECT ROW(NULL, NULL)::ext.pair) sub WHERE sub.pair IS NULL;

-- name: b2_except_literal_left :many
-- expect: NN
SELECT sub.pair FROM (SELECT '(,)' AS pair EXCEPT SELECT ROW(1, 'a')::ext.pair) sub WHERE sub.pair IS NULL;

-- name: b2_intersect_literal_left :many
-- expect: NN
SELECT sub.pair FROM (SELECT '(,)' AS pair INTERSECT SELECT ROW(NULL, NULL)::ext.pair) sub WHERE sub.pair IS NULL;

-- name: b3_coalesce_typed_null :many
-- expect: NN
SELECT u.id FROM shop.users u WHERE COALESCE('(,)', NULL::ext.pair) IS NULL;

-- name: b3_case_typed_null :many
-- expect: ⊤
-- note: id <= 0 gives NULL::ext.pair (kept, NULL); '(,)' read as ext.pair is a row of NULL fields, which IS NULL and is a value (kept, set)
SELECT sub.pair FROM (SELECT CASE WHEN u.id > 0 THEN '(,)' ELSE NULL::ext.pair END AS pair FROM shop.users u) sub WHERE sub.pair IS NULL;

-- name: b4_star_cast :many
-- expect: ⊤
SELECT n.body FROM shop.notes n WHERE n.*::text IS NOT NULL;

-- name: b5_child_as_parent :many
-- expect: ⊤
SELECT c.e FROM rv.chi c WHERE c::rv.par IS NOT NULL;

-- name: b6_two_fields_one_name :many
-- expect: NN
SELECT (sub.two).dup FROM (SELECT two FROM (SELECT 1 AS dup, u AS dup FROM shop.users u) two) sub;

-- name: b6_two_fields_one_name_is_null :many
-- expect: ⊤
SELECT CASE WHEN (sub.two).dup IS NOT NULL THEN 1 END FROM (SELECT two FROM (SELECT u AS dup, 1 AS dup FROM shop.users u) two) sub WHERE NOT ((sub.two).dup IS NULL);

-- name: b8_bare_name :many
-- expect: NUL
SELECT inner_q.picked FROM (SELECT NULL::int AS u) outer_q, LATERAL (SELECT u AS picked FROM shop.users u) inner_q;
