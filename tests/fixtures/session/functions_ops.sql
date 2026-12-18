-- user comparison operators that PostgreSQL runs where sqlglot shows no operator node
-- (IN, NOT IN, IS DISTINCT FROM, BETWEEN, CASE x WHEN, NULLIF); written for the introspection
-- update, every answer checked against PostgreSQL's rows on random data sets (see the report)
-- search_path: ext, ext_ops

-- name: o_in :many
-- expect: ⊤
-- note: ext_ops.=(int, text) gives NULL for a positive int: so does IN
SELECT t.i2 IN (t.s2) FROM t;

-- name: o_not_in :many
-- expect: ⊤
-- note: NOT IN runs <>: ext_ops.<>(int, text)
SELECT t.i2 NOT IN (t.s2, t.s2) FROM t;

-- name: o_distinct :many
-- expect: ⊤
-- note: IS DISTINCT FROM is NULL when = gives NULL on two values
SELECT t.i2 IS DISTINCT FROM t.s2 FROM t;

-- name: o_between :many
-- expect: ⊤
SELECT t.i2 BETWEEN t.s2 AND t.s2 FROM t;

-- name: o_case_when :many
-- expect: ⊤
-- witness: INSERT INTO ext.t (id, i2, s2, nr) VALUES (1, 0, '0', '[1,2)')
-- note: CASE x WHEN v runs x = v: a NULL comparison takes the ELSE
SELECT CASE t.i2 WHEN t.s2 THEN NULL ELSE 1 END FROM t;

-- name: o_nullif :many
-- expect: ⊤
-- witness: INSERT INTO ext.t (id, i2, s2, nr) VALUES (1, 0, '0', '[1,2)')
SELECT NULLIF(t.i2, t.s2) FROM t;

-- name: o_explicit :many
-- expect: ⊤
SELECT t.i2 = t.s2 FROM t;

-- name: o_builtin_kept :many
-- expect: NN NN NN
-- note: PostgreSQL: int = int stays the built-in. The engine doesn't know operand types: ext_ops.=(int, text) may run for any =, so IN and BETWEEN are maybe NULL; CASE x WHEN 1 THEN 1 ELSE 2 is never NULL either way
SELECT t.i2 IN (1, 2), CASE t.i2 WHEN 1 THEN 1 ELSE 2 END, t.i2 BETWEEN 1 AND 2 FROM t;

-- name: o_where_in :many
-- expect: NN
-- witness: INSERT INTO ext.t (id, i2, s, s2, nr) VALUES (1, 0, '0', 'x', '[1,2)')
-- note: IN (t.s) runs ext_ops.=(int, text), true only when t.s = t.i2::text: t.s is never NULL on a row kept
SELECT t.s FROM t WHERE t.i2 IN (t.s);
