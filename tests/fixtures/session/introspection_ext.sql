-- user aggregates (initial state, STRICT transition function, FILTER), IMMUTABLE and VOLATILE
-- calls, schema-qualified calls, as introspection reads them; written for the introspection
-- update, every answer checked against PostgreSQL's rows on random data sets (see the report)
-- search_path: ext

-- name: o_user_agg_empty :many
-- expect: NUL
-- note: ext.ua_sum has no initial state and a STRICT transition function: NULL over no row. Engine: a user aggregate: maybe NULL (the engine reads no aggregate definition)
SELECT ua_sum(t.i) FROM t WHERE false;

-- name: o_user_agg_null_args :many
-- expect: NUL
-- note: a STRICT transition function skips the rows with a NULL argument: none contributes. Engine: a user aggregate: maybe NULL (the engine reads no aggregate definition)
SELECT ua_sum(t.i) FROM t WHERE t.i IS NULL;

-- name: o_user_agg_rows :many
-- expect: ⊤
SELECT ua_sum(t.i) FROM t;

-- name: o_user_agg_initcond :many
-- expect: NN
-- note: ext.ua_lax starts at 0 and its step never gives NULL: the engine reads no function body
SELECT ua_lax(t.i) FROM t WHERE false;

-- name: o_user_agg_filter :many
-- expect: NUL
-- note: engine: a user aggregate: maybe NULL (the engine reads no aggregate definition)
SELECT ua_sum(t.i) FILTER (WHERE false) FROM t;

-- name: o_immutable_shared :many
-- expect: NN NN
-- note: uf_strict is IMMUTABLE STRICT: the same call gives the same value, and needs t.i set
SELECT t.i, uf_strict(t.i) FROM t WHERE uf_strict(t.i) IS NOT NULL;

-- name: o_volatile_not_shared :many
-- expect: ⊤
-- note: uf_vol is VOLATILE: another call may give NULL
SELECT uf_vol(t.i) FROM t WHERE uf_vol(t.i) IS NOT NULL;

-- name: o_qualified :many
-- expect: NUL NN
SELECT ext.uf_strict(NULL), ext.uf_bool(NULL) IS NULL;
