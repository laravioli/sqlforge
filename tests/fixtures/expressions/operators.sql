-- operators, CASE and scalar subqueries a parser once read wrong

-- name: glot_000 :many
-- expect: NN
SELECT (SELECT 1) FROM pz.a ORDER BY 1;

-- name: glot_001 :many
-- expect: NN
SELECT 2 BETWEEN SYMMETRIC 2 AND 1;

-- name: glot_002 :many
-- expect: NN
SELECT CASE WHEN FALSE THEN 1 ELSE (SELECT 2) END FROM pz.a;

-- name: glot_003 :many
-- expect: NN
SELECT CASE WHEN TRUE THEN (SELECT 1) ELSE (SELECT 2) END FROM pz.a;

-- name: glot_004 :many
-- expect: ⊤
SELECT CASE WHEN a.x > 0 THEN a.y WHEN TRUE THEN 2 END FROM pz.a;

-- name: glot_005 :many
-- expect: NN
SELECT CAST(a.id AS TEXT) || 'x' AS c FROM pz.a;

-- name: glot_006 :many
-- expect: ⊥
-- note: ALL over an empty array is true: NOT true keeps no row
SELECT a.id FROM pz.a WHERE NOT (a.g > ALL ('{}'::int[]));

-- name: glot_007 :many
-- expect: NN
SELECT a.id FROM pz.a WHERE a.id BETWEEN SYMMETRIC 2 AND a.y;

-- name: glot_008 :many
-- expect: ⊤
SELECT a.s ^@ 'a' FROM pz.a;

-- name: glot_009 :many
-- expect: NN
-- note: (a.x = 1) IS TRUE: IS binds looser than =
SELECT a.x = 1 IS TRUE FROM pz.a;

-- name: glot_010 :many
-- expect: ⊤
SELECT a.x > ALL (ARRAY[1, 2]) FROM pz.a;

-- name: glot_011 :many
-- expect: ⊤
SELECT like(a.s, 'a%') FROM pz.a;

-- name: glot_012 :many
-- expect: ⊤
SELECT regexp_like(a.s, 'A', 'i') FROM pz.a;

-- name: glot_013 :many
-- expect: ⊤
SELECT to_tsvector(a.s) @@ to_tsquery('x') FROM pz.a;

-- name: like_filter :many
-- expect: NN
-- note: LIKE (textlike) is strict: a row the filter keeps has s
SELECT t.s FROM pz.t t WHERE t.s LIKE 'x%';

-- name: like_value :many
-- expect: NN ⊤
-- note: textlike, called, never returns NULL: NULL exactly when an argument is
SELECT t.s2 LIKE 'x%', t.s LIKE 'x%' FROM pz.t t;

-- name: plus_filter :many
-- expect: NN
-- note: a + 1 is NULL exactly when a is (int4pl is strict, never NULL called), and > is strict
-- witness: INSERT INTO pz.t (id, a, c, s2, g, rn) VALUES (1, 7, 1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT t.a FROM pz.t t WHERE t.a + 1 > 5;

-- name: plus_value :many
-- expect: NN ⊤
SELECT t.c + 1, t.a * t.c FROM pz.t t;

-- name: text_concat :many
-- expect: NN ⊤
-- note: text || text (textcat) is strict, never NULL called
SELECT t.s2 || 'x', t.s || t.s2 FROM pz.t t;

-- name: array_concat :many
-- expect: NN ⊤
-- note: anyarray || anyarray (array_cat) isn't strict: a NULL side is a no-op, NULL when both are
SELECT t.arr || ARRAY[1], t.arr || t.arr FROM pz.t t;

-- name: user_strict_operator_filter :many
-- expect: NN NN
-- note: intro_cmp.~~~ runs int4ge, strict, and is in no btree family: a row the filter keeps has a and b
SELECT t.a, t.b FROM pz.t t WHERE t.a OPERATOR(intro_cmp.~~~) t.b;

-- name: user_strict_operator_value :many
-- expect: NN
-- note: int4ge, which ~~~ runs, never returns NULL called
SELECT t.c OPERATOR(intro_cmp.~~~) t.id FROM pz.t t;

-- name: lax_btree_filter :many
-- expect: ⊤
-- note: lax_btree.<# is a btree comparison whose function isn't strict and is true on a NULL a: such a row is kept
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT t.a FROM pz.t t WHERE t.a OPERATOR(lax_btree.<#) t.b;

-- name: lax_btree_value :many
-- expect: NN
-- note: true on a NULL side, its order on two values: never NULL. The engine reads a function that isn't strict as unknown on a NULL side
SELECT t.a OPERATOR(lax_btree.<#) t.b FROM pz.t t;

-- name: lax_btree_any_column_array :many
-- expect: ⊤
-- note: lax_btree.<# isn't strict: against an element of an array it doesn't show, a NULL a is compared too, true here: such a row is kept
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, arr) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr, '{1}')
SELECT t.a FROM pz.t t WHERE t.a OPERATOR(lax_btree.<#) ANY (t.arr);

-- name: like_any_filter :many
-- expect: NN
-- note: textlike is strict: on a NULL s, s LIKE ANY (ARRAY[...]) is NULL
SELECT t.s FROM pz.t t WHERE t.s LIKE ANY (ARRAY['a%', 'b%']);

-- name: like_any_column_array :many
-- expect: NN
-- note: on a NULL s NULL, over an empty array false: either way no row
SELECT t.s FROM pz.t t WHERE t.s LIKE ANY (t.tarr);

-- name: like_any_null_element :many
-- expect: ⊥
-- note: a NULL element gives NULL, the only element: no row
SELECT 1 AS r FROM pz.t t WHERE t.s2 LIKE ANY (ARRAY[NULL::text]);

-- name: like_all_empty :many
-- expect: ⊥
-- note: ALL over an empty array is true, on a NULL s too: NOT true keeps no row
SELECT 1 AS r FROM pz.t t WHERE NOT (t.s LIKE ALL ('{}'::text[]));

-- name: row_compare_lax_compare_function :many
-- expect: NN
-- note: pt's < is in lax_ops, the family the row comparison reads (the lower OID), whose compare function takes a NULL as equal: the first pair is equal, the second decides, true. The engine reads a compare function that isn't strict as unknown on a NULL side
SELECT ROW(NULL::intro_fn.pt, ROW(1)::intro_fn.pt) OPERATOR(intro_fn.<) ROW(NULL::intro_fn.pt, ROW(2)::intro_fn.pt) AS r;
