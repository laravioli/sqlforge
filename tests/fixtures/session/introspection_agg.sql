-- a user aggregate named like a built-in (ext_agg.upper(int)): the statement's one call of that
-- name is the one PostgreSQL resolved; written for the introspection update, every answer checked
-- against PostgreSQL's rows on random data sets (see the report)
-- search_path: ext, ext_agg

-- name: o_shadow_agg_sole :many
-- expect: NUL
-- note: ext_agg.upper(int), the statement's one upper: the user aggregate, NULL over no row. Engine: a user aggregate: maybe NULL (the engine reads no aggregate definition)
SELECT upper(t.i) FROM t WHERE false;

-- name: o_shadow_agg_two :many
-- expect: NUL NN
-- note: two calls named upper, one user aggregate, one built-in: which is which is unknown
SELECT upper(t.i), upper('x') FROM t WHERE false;
