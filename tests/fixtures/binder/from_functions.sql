-- FROM functions: a function with only a table alias (a base-type result is one column named by
-- the alias), LATERAL before a function (implied: it changes nothing), and a set-returning
-- function over a subquery in a select list. A parser's bug reports' repros, rewritten over
-- public.posts (tags text[]) and ext.us_table(n int) RETURNS TABLE (a int, b text)

-- name: alias_only_unnest :many
-- expect: ⊤
SELECT tag FROM posts AS t, unnest(t.tags) AS tag;

-- name: alias_only_with_ordinality :many
-- expect: NN NN
SELECT g, ordinality FROM generate_series(1, 3) WITH ORDINALITY AS g;

-- name: alias_only_object_keys :many
-- expect: ⊥
-- note: the empty object has no key
SELECT k FROM posts AS t, jsonb_object_keys('{}'::jsonb) AS k;

-- name: function_after_comma :many
-- expect: NN NN NN ⊤ ⊤ NN ⊤[⊤] ⊤ NN ⊤[⊤] NN ⊤ NN ⊤
SELECT * FROM posts AS t, ext.us_table(t.id) AS x;

-- name: function_after_lateral :many
-- expect: NN NN NN ⊤ ⊤ NN ⊤[⊤] ⊤ NN ⊤[⊤] NN ⊤ NN ⊤
SELECT * FROM posts AS t CROSS JOIN LATERAL ext.us_table(t.id) AS x;

-- name: unnest_of_a_subquery :many
-- expect: NN
SELECT unnest((SELECT array_agg(t.id) FROM posts AS t)) AS v;
