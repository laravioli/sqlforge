-- minimal repros of the function fuzzer, with user functions named like built-ins
-- search_path: ext, ext_shadow

-- name: repro_007 :many
-- expect: ⊤
-- note: count(text) is ext_shadow.count, a function NULL on '' (an exact match beats count("any"))
-- note: count(text): a user function, read as COUNT
SELECT count(t.s2) AS c FROM t;

-- name: repro_008 :many
-- expect: NUL
-- note: count(int) is ext_shadow.count, an aggregate of int4pl without initcond: NULL when every input is NULL
-- note: count(int): a user aggregate, read as COUNT
SELECT count(t.i) AS c FROM t WHERE t.i IS NULL;

-- name: repro_009 :many
-- expect: ⊤
-- note: now(int): a user function, read as CURRENT_TIMESTAMP
SELECT now(t.i2) AS c FROM t;

-- name: repro_011 :many
-- expect: NUL
-- note: ext_shadow.mod(a, b) is nullif(a, b): NULL on equal arguments
-- note: mod(text, text): a user function, read as %
SELECT mod(t.s2, t.s2) AS c FROM t;

-- name: repro_012 :many
-- expect: NUL
-- note: ext_shadow.power(a, b) is nullif(a, b)
-- note: power(text, text): a user function, read as ^
SELECT power(t.s2, t.s2) AS c FROM t;

-- name: repro_013 :many
-- expect: NUL
-- note: ext_shadow.div(a, b) is nullif(a, b)
-- note: div(text, text): a user function, read as CAST(a / b)
SELECT div(t.s2, t.s2) AS c FROM t;

-- name: repro_014 :many
-- expect: NUL
-- note: ext_shadow.like is NULL on equal arguments
-- note: like(int, int): a user function, read as LIKE
SELECT like(t.id, t.id) AS c FROM t;

-- name: repro_015 :many
-- expect: NUL
-- note: ext_shadow.regexp_like is NULL on equal arguments
-- note: regexp_like(int, int): a user function, read as ~
SELECT regexp_like(t.id, t.id) AS c FROM t;

-- name: repro_016 :many
-- expect: NUL
-- note: ext_shadow.jsonb_contains is NULL on equal arguments
-- note: jsonb_contains(int, int): a user function, read as @>
SELECT jsonb_contains(t.id, t.id) AS c FROM t;

-- name: repro_020 :many
-- expect: NUL
-- note: the operator ext_shadow.+ is nullif(a, b)
-- note: text + text: a user operator
SELECT t.s2 + t.s2 AS c FROM t;

-- name: repro_021 :many
-- expect: ⊤
-- note: the cast runs ext_shadow.int_to_pair: NULL when x > 1
-- note: int::ext.pair: a user cast
SELECT t.id::ext.pair AS c FROM t;

-- name: repro_029 :many
-- expect: ⊤
-- note: int_to_pair(NULL) is ROW(NULL, NULL), which IS NULL too
-- note: f(x) IS NULL on a composite result with only NULL fields
SELECT int_to_pair(t.i) AS c FROM t WHERE int_to_pair(t.i) IS NULL;

-- name: repro_031 :many
-- expect: ⊤
-- witness: INSERT INTO ext.t (id, i2, s2, nr) VALUES (1, 0, 'x', '[1,2)')
-- note: concat(text, unknown) is ext_shadow.concat, nullif(a, b): NULL when t.s2 = 'x'
-- note: concat(text, text) in the database: concat loses its rule
SELECT concat(t.s2, 'x') AS c FROM t;

-- name: repro_033 :many
-- expect: NN
-- note: pg_catalog comes first: lower is the built-in
-- note: lower(text) in another schema: lower loses its rule
SELECT lower(t.s2) AS c FROM t;

-- name: repro_035 :many
-- expect: ⊤ NN
-- note: max(int, int) scalar user function
SELECT max(t.id, t.i2) AS c, t.id AS k FROM t;
