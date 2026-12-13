-- minimal repros of the function fuzzer, with its user functions
-- search_path: ext

-- name: repro_017 :many
-- note: nvl(int, int): a user function, read as COALESCE
SELECT nvl(t.id, t.id) AS c FROM t;

-- name: repro_018 :many
-- note: uuid(x) is a function-style cast (4.2.9): PostgreSQL calls ext.uuid(text) first, which may give NULL
SELECT uuid(t.s2) AS c FROM t;

-- name: repro_019 :many
-- note: xor(bool, bool): a user function, read as XOR
SELECT xor(t.b, t.b) AS c FROM t;

-- name: repro_023 :many
-- note: uf_variadic(x, NULL): a STRICT user function with VARIADIC int[]
SELECT uf_variadic(t.id, NULL::int) AS c FROM t;
