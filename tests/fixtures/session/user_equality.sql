-- a user's = where PostgreSQL runs the type's =: NULLIF, CASE x WHEN v and IS DISTINCT FROM
-- (findings H.65). user_eq.eq_null(int, text) isn't STRICT and is true on a NULL;
-- user_eq.never(dint, dint) is always false, so d = d is false. Neither operator is a btree
-- comparison: its truth is unknown, on NULLs too
-- search_path: user_eq

-- name: ue_nullif_self :many
-- expect: ⊤
-- note: never says t.d = t.d is false: NULLIF keeps t.d, a value or a NULL
SELECT NULLIF(t.d, t.d) AS r FROM t;

-- name: ue_nullif_null_right :many
-- expect: NN
-- note: eq_null(t.id, NULL) is true, but NULLIF never calls = on a NULL: t.id comes back
SELECT NULLIF(t.id, t.s) AS r FROM t WHERE t.s IS NULL;

-- name: ue_case_on_null :many
-- expect: NN
-- note: eq_null(NULL, t.s) is true: on a NULL t.i the arm is taken, 1
SELECT CASE t.i WHEN t.s THEN 1 END AS r FROM t WHERE t.i IS NULL;

-- name: ue_nullif_rows :many
-- expect: NUL
-- note: user_eq's = of pt reads the first fields only: (1, NULL) = (1, 1) is true, so
-- NULLIF gives NULL (PostgreSQL's record = would say they differ)
SELECT NULLIF(ROW(1, NULL)::pt, ROW(1, 1)::pt) AS r;

-- name: ue_distinct_self :many
-- expect: NN
-- note: never says t.d = t.d is false: t.d IS DISTINCT FROM t.d is true on a value, so
-- a row comes back
SELECT t.id FROM t WHERE t.d IS DISTINCT FROM t.d;

-- name: ue_case_strict :many
-- expect: NN
-- note: never(dint, dint) is strict: on a NULL t.d it isn't called and the arm isn't taken; on a value it is false: 2 (the engine can't know never's answer, only that the arm needs t.d)
SELECT CASE t.d WHEN 1::dint THEN t.d ELSE 2 END AS r FROM t;
