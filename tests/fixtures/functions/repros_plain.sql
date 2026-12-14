-- minimal repros of the function fuzzer, no user function in the search path

-- name: repro_000 :many
-- expect: ⊤
-- note: lower(range) is NULL on an empty range
SELECT lower(t.nr) AS c FROM ext.t;

-- name: repro_001 :many
-- expect: ⊤
-- note: upper(range) is NULL on an unbounded range
SELECT upper(t.r) AS c FROM ext.t WHERE t.r IS NOT NULL;

-- name: repro_002 :many
-- expect: NUL
-- note: lower of an empty multirange is NULL
-- note: lower(multirange) of an empty multirange
SELECT lower('{}'::int4multirange) AS c;

-- name: repro_003 :many
-- expect: ⊤
-- note: lower(range) known non-NULL in WHERE: wrong knowledge
SELECT t.r AS c FROM ext.t WHERE upper(t.r) IS NULL;

-- name: repro_004 :many
-- expect: NUL
-- note: regexp_like is STRICT: a NULL flags argument gives NULL
-- note: regexp_like(s, p, NULL): the flags argument is dropped
SELECT regexp_like(t.s2, 'a', NULL) AS c FROM ext.t;

-- name: repro_005 :many
-- expect: NN
-- note: regexp_like(s, p, 'i') shares the atom of s ~ p
SELECT t.s2 AS c FROM ext.t WHERE regexp_like(t.s2, 'A', 'i') AND NOT t.s2 ~ 'A';

-- name: repro_006 :many
-- expect: NN
-- note: like(s, p) is read as p LIKE s
SELECT t.s2 AS c FROM ext.t WHERE like(t.s2, 'a%') AND NOT ('a%' LIKE t.s2);

-- name: repro_022 :many
-- expect: NN
-- note: the VARIADIC array ['a', NULL] is not NULL; jsonb_delete skips its NULL keys
-- note: jsonb_delete(j, 'a', NULL): STRICT, but the NULL travels inside the VARIADIC array
SELECT jsonb_delete('{"a": 1}'::jsonb, 'a', NULL) AS c;

-- name: repro_024 :many
-- expect: NN NN
-- note: ceil(...) WITH ORDINALITY in FROM: crash
SELECT x.* FROM ceil(1.5) WITH ORDINALITY AS x;

-- name: repro_025 :many
-- expect: NN NUL[⊥] NUL[⊥]
-- note: 'a b' holds no position: positions and weights are NULL on each lexeme
-- note: unnest(tsvector) in FROM: three columns, named as one
SELECT x.* FROM unnest('a b'::tsvector) AS x;

-- name: repro_026 :many
-- expect: NUL
-- note: max(t.i) is an aggregate of the outer query: one row, on no input row (s2 is NOT NULL)
-- note: outer-level aggregate: the outer query returns one row
SELECT (SELECT max(t.i)) AS c FROM ext.t WHERE t.s2 IS NULL;

-- name: repro_027 :many
-- expect: NUL
-- note: max(t.i) is an aggregate of the outer query (t.id is NOT NULL: no input row)
-- note: outer-level aggregate, subquery over an empty table
SELECT (SELECT max(t.i) FROM ext.u LIMIT 1) AS c FROM ext.t WHERE t.id IS NULL;

-- name: repro_030 :many
-- expect: ⊤ NN NN
-- note: the setting exists after the first run's set_config: NULL then, 'v' after
-- note: STABLE call shared across set_config
SELECT current_setting('fz.never_set_30', true) AS a, set_config('fz.never_set_30', 'v', false) AS b, current_setting('fz.never_set_30', true) AS c;

-- name: repro_032 :many
-- expect: NN
-- note: concat skips NULL arguments
-- note: concat without user functions
SELECT concat(t.s2, 'x') AS c FROM ext.t;

-- name: repro_034 :many
-- expect: NN
-- note: lower(text) without user functions
SELECT lower(t.s2) AS c FROM ext.t;
