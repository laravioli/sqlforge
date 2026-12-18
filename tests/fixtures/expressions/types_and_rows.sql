-- rows and their types (findings theme 1): a set operation's sides typed as its column
-- (H.54), ROW(...)::t when t has a dropped attribute (H.57), rows through COALESCE, CASE,
-- NULLIF, a cast and ROW(...), each value typed by its tree node
-- search_path: tree_map

-- name: setop_child_side_first :many
-- expect: ⊤
-- note: PostgreSQL types the column parent and leaves the left side child's row (transformSetOperationTree): fieldnum 3 is parent's d, nullable, where child's third field is c, NOT NULL (H.54, claimed NN before)
-- witness: INSERT INTO child (a, b, c, d) VALUES (1, 2, 3, NULL), (4, 5, 6, 7)
SELECT (u.x).d FROM (SELECT ch AS x, NULL::int AS tag FROM child ch UNION ALL SELECT p, 1 FROM ONLY parent p) u WHERE u.tag IS NULL;

-- name: setop_child_side_first_by_name :many
-- expect: NN
-- note: a child's row in a column of its parent's type keeps its fields by name, as PostgreSQL converts it: a is NOT NULL on both sides
-- witness: INSERT INTO child (a, c) VALUES (1, 3); INSERT INTO parent (a) VALUES (2)
SELECT (u.x).a FROM (SELECT ch AS x FROM child ch UNION ALL SELECT p FROM ONLY parent p) u;

-- name: setop_parent_side_first :many
-- expect: ⊤
-- note: the child's rows of the right side, read as parent's: d nullable
-- witness: INSERT INTO child (a, b, c, d) VALUES (1, 2, 3, NULL), (4, 5, 6, 7)
SELECT (u.x).d FROM (SELECT p AS x, NULL::int AS tag FROM ONLY parent p UNION ALL SELECT ch, 1 FROM child ch) u WHERE u.tag IS NOT NULL;

-- name: row_last_gone_not_null :many
-- expect: ⊥
-- note: ROW(...)::last_gone holds a NULL constant for the dropped c; with a column inside, the planner splits IS NOT NULL per argument and that NULL makes it false (eval_const_expressions, H.57)
SELECT t.a FROM last_gone t WHERE ROW(t.a, t.b)::last_gone IS NOT NULL;

-- name: row_mid_gone_not_null :many
-- expect: ⊥
-- note: the same with the dropped attribute in the middle (H.57)
SELECT u.a FROM mid_gone u WHERE ROW(u.a, u.b)::mid_gone IS NOT NULL;

-- name: row_mid_gone_not_not_null :many
-- expect: NN
-- note: IS NOT NULL is false, so NOT of it keeps every row (H.57, claimed ⊥ before: unsound)
-- witness: INSERT INTO mid_gone VALUES (1, 2)
SELECT u.a FROM mid_gone u WHERE NOT (ROW(u.a, u.b)::mid_gone IS NOT NULL);

-- name: row_last_gone_constants :many
-- expect: NN
-- note: a ROW of constants is folded into one row value, whose test skips the dropped attribute: true (H.57, claimed ⊥ before: unsound)
SELECT 1 AS c WHERE ROW(1, 2)::last_gone IS NOT NULL;

-- name: row_mid_gone_constants :many
-- expect: NN
-- note: folded too: true
SELECT 1 AS c WHERE ROW(1, 2)::mid_gone IS NOT NULL;

-- name: row_mid_gone_is_null :many
-- expect: NN
-- note: IS NULL agrees with the NULL constant: true when the live fields are all NULL, folded or split
-- witness: INSERT INTO mid_gone VALUES (1, 2)
SELECT u.a FROM mid_gone u WHERE ROW(NULL::int, NULL::int)::mid_gone IS NULL;

-- name: row_mid_gone_param :many
-- expect: NN
-- note: :p1 is a constant in a custom plan only: folded there (a row when :p1 isn't NULL), split in a generic plan (no row)
-- witness:
-- witness_params: 1
SELECT 1 AS c WHERE ROW(:p1::int, 2)::mid_gone IS NOT NULL;

-- name: coalesce_row_field :many
-- expect: NN
-- note: COALESCE of two rows is the first that isn't NULL, field by field: c is NOT NULL
-- witness: INSERT INTO child (a, c) VALUES (1, 3)
SELECT (COALESCE(ch, ch)).c FROM child ch;

-- name: case_row_field :many
-- expect: NN
-- note: CASE of rows is the arm taken, field by field
-- witness: INSERT INTO child (a, b, c) VALUES (1, 1, 3), (2, NULL, 4)
SELECT (CASE WHEN ch.b > 0 THEN ch ELSE ch END).c FROM child ch;

-- name: cast_child_to_parent_fields :many
-- expect: NN ⊤
-- note: ch::parent converts by name (ConvertRowtypeExpr): a NOT NULL, d nullable
-- witness: INSERT INTO child (a, c, d) VALUES (1, 3, NULL), (2, 4, 5)
SELECT (ch::parent).a, (ch::parent).d FROM child ch;

-- name: nullif_row_field :many
-- expect: NUL
-- note: two rows equal by record equality, where NULL fields are equal: NULLIF(ch, ch) is always NULL
-- witness: INSERT INTO child (a, c) VALUES (1, 3)
SELECT (NULLIF(ch, ch)).c FROM child ch;

-- name: row_constructor_field :many
-- expect: NN
-- note: ROW(...)'s fields are its arguments, f1, f2: c is NOT NULL
-- witness: INSERT INTO child (a, c) VALUES (1, 3)
SELECT (ROW(ch.a, ch.c)).f2 FROM child ch;

-- name: row_typed_field_after_drop :many
-- expect: NN
-- note: ROW(1, 'x')::pair holds a NULL constant for pair's dropped attribute: b is attribute 3, the argument 'x'
SELECT (ROW(1, 'x')::pair).b AS b;
