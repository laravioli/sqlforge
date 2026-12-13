-- names other dialects give a built-in meaning (nvl, ifnull, day, charindex...), built-in names
-- with an arity PostgreSQL's own doesn't take (now(1), max(a, b)...), a quoted function name,
-- and type names (object, string, variant, list, "Text"): for PostgreSQL each is the user's
-- object of that name, found on the search path (schema shadow, db/schema.sql). A parser that
-- knew other dialects once read them as its own built-ins (its bug reports' repros, rewritten
-- over VALUES lists so that PostgreSQL prepares them).
-- search_path: shadow, public

-- name: nvl_call :many
-- expect: NN
-- note: shadow.nvl is coalesce(a, b)
SELECT nvl(a, b) FROM (VALUES (1, 2)) AS v(a, b);

-- name: ifnull_call :many
-- expect: NUL
SELECT ifnull(a, b) FROM (VALUES ('x', 'y')) AS v(a, b);

-- name: day_call :many
-- expect: NUL
SELECT day(d) FROM (VALUES (date '2026-01-01')) AS v(d);

-- name: charindex_call :many
-- expect: NUL
SELECT charindex(a, b) FROM (VALUES ('x', 'y')) AS v(a, b);

-- name: array_contains_call :many
-- expect: NUL
SELECT array_contains(a, b) FROM (VALUES (ARRAY[1], 1)) AS v(a, b);

-- name: count_if_call :many
-- expect: NUL
SELECT count_if(a) FROM (VALUES (true)) AS v(a);

-- name: generate_series_of_text :many
-- expect: NUL
SELECT generate_series('x');

-- name: now_with_an_argument :many
-- expect: NUL
SELECT now(1);

-- name: max_of_two :many
-- expect: NUL
SELECT max(a, b) FROM (VALUES (1, 2)) AS v(a, b);

-- name: log10_of_two :many
-- expect: NUL
SELECT log10(a, b) FROM (VALUES (1.0, 2.0)) AS v(a, b);

-- name: left_of_three :many
-- expect: NUL
SELECT left(a, b, c) FROM (VALUES ('abc', 1, 2)) AS v(a, b, c);

-- name: string_agg_of_one :many
-- expect: NUL
SELECT string_agg(a) FROM (VALUES ('x')) AS v(a);

-- name: like_call :many
-- expect: NN
-- note: like(text, text) is the built-in: 'abc' LIKE 'a%'
-- note: PostgreSQL's like(s, p) is s LIKE p (textlike)
SELECT like(s, 'a%') FROM (VALUES ('abc')) AS v(s);

-- name: cast_to_object :many
-- expect: NN
SELECT x::object FROM (VALUES ('(1,a)')) AS v(x);

-- name: cast_to_string :many
-- expect: NN
SELECT x::string FROM (VALUES ('(1)')) AS v(x);

-- name: cast_to_variant :many
-- expect: NN
SELECT x::variant FROM (VALUES ('(1,a)')) AS v(x);

-- name: cast_to_list :many
-- expect: NN
SELECT x::list FROM (VALUES ('(1,a)')) AS v(x);

-- name: cast_to_quoted_text :many
-- expect: NN
SELECT x::"Text" FROM (VALUES ('(1)')) AS v(x);

-- name: cast_to_quoted_string :many
-- expect: NN
SELECT x::"string" FROM (VALUES ('(1)')) AS v(x);

-- name: quoted_lower :many
-- expect: NUL
-- note: a quoted function name is case-sensitive: "Lower"(x) is not lower(x)
SELECT "Lower"(x) FROM (VALUES ('A')) AS v(x);

-- name: quoted_nvl :many
-- expect: NUL
SELECT "NVL"(a, b) FROM (VALUES (1, 2)) AS v(a, b);
