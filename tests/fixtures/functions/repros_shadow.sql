-- minimal repros of the function fuzzer, with user functions named like built-ins
-- search_path: ext, ext_shadow

-- name: repro_007 :many
-- note: count(text): a user function, read as COUNT
SELECT count(t.s2) AS c FROM t;

-- name: repro_008 :many
-- note: count(int): a user aggregate, read as COUNT
SELECT count(t.i) AS c FROM t WHERE t.i IS NULL;

-- name: repro_009 :many
-- note: now(int): a user function, read as CURRENT_TIMESTAMP
SELECT now(t.i2) AS c FROM t;

-- name: repro_011 :many
-- note: mod(text, text): a user function, read as %
SELECT mod(t.s2, t.s2) AS c FROM t;

-- name: repro_012 :many
-- note: power(text, text): a user function, read as ^
SELECT power(t.s2, t.s2) AS c FROM t;

-- name: repro_013 :many
-- note: div(text, text): a user function, read as CAST(a / b)
SELECT div(t.s2, t.s2) AS c FROM t;

-- name: repro_014 :many
-- note: like(int, int): a user function, read as LIKE
SELECT like(t.id, t.id) AS c FROM t;

-- name: repro_015 :many
-- note: regexp_like(int, int): a user function, read as ~
SELECT regexp_like(t.id, t.id) AS c FROM t;

-- name: repro_016 :many
-- note: jsonb_contains(int, int): a user function, read as @>
SELECT jsonb_contains(t.id, t.id) AS c FROM t;

-- name: repro_020 :many
-- note: text + text: a user operator
SELECT t.s2 + t.s2 AS c FROM t;

-- name: repro_021 :many
-- note: int::ext.pair: a user cast
SELECT t.id::ext.pair AS c FROM t;

-- name: repro_029 :many
-- note: f(x) IS NULL on a composite result with only NULL fields
SELECT int_to_pair(t.i) AS c FROM t WHERE int_to_pair(t.i) IS NULL;

-- name: repro_031 :many
-- note: concat(text, text) in the database: concat loses its rule
SELECT concat(t.s2, 'x') AS c FROM t;

-- name: repro_033 :many
-- note: lower(text) in another schema: lower loses its rule
SELECT lower(t.s2) AS c FROM t;

-- name: repro_035 :many
-- note: max(int, int) scalar user function
SELECT max(t.id, t.i2) AS c, t.id AS k FROM t;
