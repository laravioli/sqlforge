-- the statements test_extension_setop_casts.py asks the sqlforge_tree extension for
-- (pgext/), on schema setop_casts (db/setop_casts.sql): a set operation's arm of another
-- type than its column, each kind of cast the planner puts on it, and where a set operation
-- can be. Each set operation is read under SELECT 1 or EXISTS: these statements check the
-- tree's casts; the NULLs they give are expressions/setop_casts.sql's

-- name: user_cast :many
-- expect: NN
SELECT 1 AS one FROM (SELECT 'y'::setop_casts.e2 AS v UNION ALL SELECT 'x'::setop_casts.e1) u;

-- name: user_cast_rows :many
-- expect: NN
SELECT 1 AS one FROM (
    SELECT ROW(1)::setop_casts.small AS v UNION ALL SELECT ROW(1, 2)::setop_casts.big
) u;

-- name: built_in_cast :many
-- expect: NN
SELECT 1 AS one FROM (SELECT 1 AS v UNION ALL SELECT 2::bigint) u;

-- name: domain :many
-- expect: NN
SELECT 1 AS one FROM (SELECT i.code AS c FROM setop_casts.items i UNION ALL SELECT 'a'::text) u;

-- name: both_arms :many
-- expect: NN
-- note: a domain over text and varchar: their column is text, both arms relabelled
SELECT 1 AS one FROM (
    SELECT i.code AS c FROM setop_casts.items i UNION SELECT 'a'::varchar
) u;

-- name: child_row :many
-- expect: NN
SELECT 1 AS one FROM (
    SELECT ch AS r FROM setop_casts.child ch UNION ALL SELECT p FROM ONLY setop_casts.parent p
) u;

-- name: arrays :many
-- expect: NN
-- note: int4[] under int8[]: each element cast, over a CaseTestExpr of its own
SELECT 1 AS one FROM (SELECT ARRAY[1] AS a UNION ALL SELECT ARRAY[2::bigint]) u;

-- name: array_subquery_arm :many
-- expect: NN
-- note: both arms are int4[]: no cast
SELECT 1 AS one FROM (
    SELECT ARRAY(SELECT i.id FROM setop_casts.items i) AS a UNION ALL SELECT ARRAY[2]
) u;

-- name: per_column :many
-- expect: NN
SELECT 1 AS one FROM (
    SELECT 1 AS a, 'y'::setop_casts.e2 AS b UNION ALL SELECT 2, 'x'::setop_casts.e1
) u;

-- name: nested :many
-- expect: NN
-- note: the EXCEPT's output is cast, its own arms are not
SELECT 1 AS one FROM (
    (SELECT 'x'::setop_casts.e1 AS v EXCEPT SELECT 'z'::setop_casts.e1)
    UNION ALL SELECT 'y'::setop_casts.e2
) u;

-- name: in_with_query :many
-- expect: NN
WITH w AS (SELECT 'y'::setop_casts.e2 AS v UNION ALL SELECT 'x'::setop_casts.e1)
SELECT 1 AS one FROM w;

-- name: in_sublink :one
-- expect: NN
SELECT EXISTS (SELECT 'y'::setop_casts.e2 UNION ALL SELECT 'x'::setop_casts.e1);

-- name: in_view :many
-- expect: NN
-- note: the view comes inline, its set operation with its cast
SELECT 1 AS one FROM setop_casts.mixed m;

-- name: no_columns :many
-- expect: NN
SELECT 1 AS one FROM (SELECT UNION SELECT) u;

-- name: same_types :many
-- expect: NN
SELECT 1 AS one FROM (SELECT 1 AS v UNION SELECT 2) u;
