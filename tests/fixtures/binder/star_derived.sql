-- SELECT * over a derived table then a table: the column order

-- name: star_000 :many
-- expect: NUL NN ⊤ ⊤ ⊤
SELECT * FROM (SELECT NULL::int AS a) AS s, ext.u;

-- name: star_001 :many
-- expect: NUL NN ⊤ ⊤ ⊤ NN
SELECT * FROM (SELECT NULL::int AS a) AS s JOIN ext.u ON true JOIN (SELECT 1 AS b) AS v ON true;

-- name: star_002 :many
-- expect: NUL NN ⊤ ⊤ ⊤
SELECT * FROM unnest(ARRAY[NULL::int]) AS x, ext.u;

-- name: star_003 :many
-- expect: ⊤ NN ⊤ ⊤ ⊤
SELECT * FROM (SELECT NULL::int AS a) AS s, ext.u UNION ALL SELECT 1, 1, 1, 's', NULL::jsonb;
