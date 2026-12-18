-- minimal repros of the function fuzzer, with its user functions
-- search_path: ext

-- name: repro_017 :many
-- expect: NUL
-- note: ext.nvl is NULL on equal arguments
-- note: nvl(int, int): a user function, read as COALESCE
SELECT nvl(t.id, t.id) AS c FROM t;

-- name: repro_018 :many
-- expect: ⊤
-- witness: INSERT INTO ext.t (id, i2, s2, nr) VALUES (1, 0, '00000000-0000-0000-0000-000000000001', '[1,2)')
-- note: uuid(x) is a function-style cast (4.2.9): PostgreSQL calls ext.uuid(text) first, which may give NULL
SELECT uuid(t.s2) AS c FROM t;

-- name: repro_019 :many
-- expect: ⊤
-- note: b <> b: false, or NULL when b is NULL
-- note: xor(bool, bool): a user function, read as XOR
SELECT xor(t.b, t.b) AS c FROM t;

-- name: repro_023 :many
-- expect: NN
-- note: STRICT, but the VARIADIC array [t.id, NULL] is not NULL: xs[1] is t.id
-- note: uf_variadic(x, NULL): a STRICT user function with VARIADIC int[]
SELECT uf_variadic(t.id, NULL::int) AS c FROM t;
