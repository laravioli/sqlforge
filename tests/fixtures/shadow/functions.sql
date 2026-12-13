-- user functions that sqlglot reads as syntax or as a built-in node
-- search_path: shadow, public

-- name: shadow_000 :many
-- expect: ⊤
-- note: sqlglot reads nvl(a, b) as COALESCE; PostgreSQL calls shadow.nvl
SELECT nvl(t1.a, t1.b) AS c FROM pz.t1;

-- name: shadow_001 :many
-- expect: NN
SELECT nvl(1, 2) AS c;

-- name: shadow_002 :many
-- expect: NN
SELECT coalesce(t1.a, 1) AS c FROM pz.t1;

-- name: shadow_003 :many
-- expect: NUL
-- note: sqlglot reads ifnull(a, b) as COALESCE; PostgreSQL calls shadow.ifnull
SELECT ifnull(t1.c, 'x') AS c FROM pz.t1;

-- name: shadow_004 :many
-- expect: ⊤
SELECT lower(t1.a) AS c FROM pz.t1;

-- name: shadow_005 :many
-- expect: ⊤
SELECT lower(t1.b) AS c FROM pz.t1 WHERE t1.b IS NOT NULL;

-- name: shadow_006 :many
-- expect: NN
-- note: lower: the built-in or shadow.lower(int); overloads are not resolved by argument type
SELECT lower(t1.d) AS c FROM pz.t1;

-- name: shadow_007 :many
-- expect: NUL
-- note: upper: the built-in or shadow.upper(int), an aggregate; which one runs depends on the argument's type, and with it whether the query aggregates
SELECT upper(t1.a) AS c FROM pz.t1 WHERE false;

-- name: shadow_008 :many
-- expect: ⊤
SELECT upper(t1.b) AS c FROM pz.t1;

-- name: shadow_009 :many
-- expect: NN
-- note: upper: the built-in or shadow.upper(int), an aggregate; overloads are not resolved by argument type
SELECT upper(t1.d) AS c FROM pz.t1;

-- name: shadow_010 :many
-- expect: NUL
-- note: concat_ws: the built-in or shadow.concat_ws(int, int), whose body (NULL) is not read
SELECT concat_ws(t1.a, t1.b) AS c FROM pz.t1;

-- name: shadow_011 :many
-- expect: NN
-- note: concat_ws: the built-in or shadow.concat_ws(int, int); overloads are not resolved by argument type
SELECT concat_ws(',', t1.d) AS c FROM pz.t1;

-- name: shadow_012 :many
-- expect: NUL
-- note: count: the built-in or shadow.count(text, text), whose body (NULL) is not read
SELECT count(t1.c, t1.d) AS c FROM pz.t1;

-- name: shadow_013 :many
-- expect: NN
-- note: count(*): shadow.count(text, text) takes two arguments, but the engine doesn't compare arities
SELECT count(*) AS c FROM pz.t1;

-- name: shadow_014 :many
-- expect: NN
-- note: count(*): shadow.count(text, text) takes two arguments, but the engine doesn't compare arities
SELECT count(*) AS c FROM pz.t1 WHERE false;

-- name: shadow_015 :many
-- expect: ⊥
-- note: like: the built-in or shadow.like(int, int), whose body (NULL) is not read
SELECT t1.id FROM pz.t1 WHERE like(t1.a, t1.b);

-- name: shadow_016 :many
-- expect: NUL
-- note: mod: the built-in or shadow.mod(text, text), whose body (NULL) is not read
SELECT mod(t1.c, t1.d) AS c FROM pz.t1;

-- name: shadow_017 :many
-- expect: NN
-- note: sqlglot reads a % b and mod(a, b) as one node (exp.Mod): shadow.mod(text, text) may run there as far as the engine can tell
SELECT t1.a % 2 AS c FROM pz.t1 WHERE t1.a IS NOT NULL;

-- name: shadow_018 :many
-- expect: NUL
-- note: jsonb_build_object: the built-in or shadow.jsonb_build_object(int), an aggregate; overloads are not resolved by argument type
SELECT jsonb_build_object(t1.a) AS c FROM pz.t1 WHERE false;

-- name: shadow_019 :many
-- expect: NN
-- note: jsonb_build_object: the built-in or shadow.jsonb_build_object(int), an aggregate; overloads are not resolved by argument type
SELECT jsonb_build_object('k', t1.a) AS c FROM pz.t1;

-- name: shadow_020 :many
-- expect: NUL
-- note: sqlglot rejects generate_series with one argument; PostgreSQL calls shadow.generate_series(text)
SELECT generate_series('x') AS c;

-- name: shadow_021 :many
-- expect: NN
SELECT g FROM generate_series(1, 3) AS g;

-- name: shadow_022 :many
-- expect: NUL
-- note: "Lower"(x) calls shadow."Lower", whose body (NULL) is not read
SELECT "Lower"(t1.d) AS c FROM pz.t1;

-- name: shadow_023 :many
-- expect: NUL
-- note: date_trunc: the built-in or shadow.date_trunc(int, int), whose body (NULL) is not read
SELECT date_trunc(t1.a, t1.b) AS c FROM pz.t1;

-- name: shadow_024 :many
-- expect: NN
-- note: date_trunc: the built-in or shadow.date_trunc(int, int); overloads are not resolved by argument type
SELECT date_trunc('day', t1.ts) AS c FROM pz.t1 WHERE t1.ts IS NOT NULL;

-- name: shadow_025 :many
-- expect: NUL
-- note: json_extract_path: the built-in or shadow.json_extract_path(int, int), whose body (NULL) is not read
SELECT json_extract_path(t1.a, t1.b) AS c FROM pz.t1;

-- name: shadow_026 :many
-- expect: NUL
-- note: div: the built-in or shadow.div(text, text), whose body (NULL) is not read
SELECT div(t1.c, t1.d) AS c FROM pz.t1;

-- name: shadow_027 :many
-- expect: NN
-- note: div: the built-in or shadow.div(text, text); overloads are not resolved by argument type.
-- PostgreSQL calls the built-in (an int isn't text), which the engine's div rule (added from infer
-- in the pglast switch) takes for any div(a, b)
SELECT div(t1.b, 1) AS c FROM pz.t1;

-- name: shadow_028 :many
-- expect: NUL
SELECT u FROM pz.t1, unnest(t1.d) AS u;

-- name: shadow_029 :many
-- expect: ⊤
-- note: ⊤ either way
SELECT u FROM pz.t1, unnest(t1.arr) AS u;

-- name: shadow_030 :many
-- expect: NN ⊤
SELECT t1.id, (SELECT upper(t2.a) FROM pz.t2 WHERE t2.id = t1.id) AS c FROM pz.t1;

-- name: shadow_031 :many
-- expect: ⊤ ⊤
SELECT t1.c, upper(t1.a) AS c FROM pz.t1 GROUP BY t1.c;

-- name: shadow_032 :many
-- expect: NN
SELECT lower(t1.c) AS c FROM pz.t1 WHERE lower(t1.c) IS NOT NULL;
