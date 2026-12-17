-- VALUES: one of its rows, as UNION ALL is one of its sides; a row's columns stay together;
-- on schema tree_map (db/tree_mapping.sql)

-- name: values_statement :many
-- expect: NN ⊤
VALUES (1, 'a'), (2, NULL);

-- name: values_in_from :many
-- expect: NN ⊤
SELECT v.a, v.b FROM (VALUES (1, 'x'), (2, NULL)) AS v (a, b);

-- name: values_lateral :many
-- expect: NN ⊤
-- note: its row reads n, on its left
SELECT v.a, v.b FROM tree_map.names n, LATERAL (VALUES (n.nick, n.full_name)) AS v (a, b);

-- name: values_filtered :many
-- expect: NN NN
-- note: the row (2, NULL) is filtered out with its NULL
SELECT v.a, v.b FROM (VALUES (1, 'x'), (2, NULL)) AS v (a, b) WHERE v.b IS NOT NULL;
