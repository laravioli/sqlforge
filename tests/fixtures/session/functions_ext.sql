-- user functions resolved along search_path: STRICT, volatility, VARIADIC, DEFAULT
-- written for the functions / aggregates / windows / arrays update; every answer was checked
-- against PostgreSQL's rows on random data sets (see the report)
-- search_path: ext

-- name: u_strict_nn :many
-- expect: ⊤
SELECT uf_strict(t.i2) FROM t;

-- name: u_strict_null :many
-- expect: NUL
SELECT uf_strict(NULL) FROM t;

-- name: u_strict_where :many
-- expect: NN NN
SELECT t.i, uf_strict(t.i) FROM t WHERE uf_strict(t.i) IS NOT NULL;

-- name: u_lax_null :many
-- expect: NN
-- note: a user function: the engine reads no function body
SELECT uf_lax(NULL);

-- name: u_vol :many
-- expect: ⊤
SELECT uf_vol(t.i) FROM t WHERE uf_vol(t.i) IS NOT NULL;

-- name: u_stable :many
-- expect: NN
SELECT uf_stable(t.i) FROM t WHERE uf_stable(t.i) IS NOT NULL;

-- name: u_variadic_packed :many
-- expect: NN
-- note: a user function: the engine reads no function body
SELECT uf_variadic(t.id, NULL) FROM t;

-- name: u_default_strict :many
-- expect: NUL
SELECT uf_default(NULL) FROM t;

-- name: u_plpgsql_where :many
-- expect: NN
SELECT t.i FROM t WHERE uf_plpgsql(t.i) > 0;

-- name: u_two_args :many
-- expect: ⊤
SELECT uf_two(t.i2, t.s2) FROM t;

-- name: u_plus_ext :many
-- expect: NN
SELECT t.id + 1 FROM t;
