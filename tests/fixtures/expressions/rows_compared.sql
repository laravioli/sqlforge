-- two rows compared by NULLIF: field by field, two NULL fields alike, as PostgreSQL
-- compares composite values outside a comparison of row constructors (record_eq;
-- findings H.79: the engine's patterns for it had stopped matching)
-- search_path: tree_map

-- name: nullif_rows_differ :many
-- expect: NN
-- note: (1, NULL) and (1, 1) differ in their second field, so NULLIF gives its first argument, a row, never NULL
-- witness:
SELECT NULLIF(ROW(1, NULL::int), ROW(1, 1)) AS v;

-- name: nullif_rows_alike :many
-- expect: NUL
-- note: (1, NULL) and (1, NULL) are equal composite values, their NULL fields alike: NULLIF gives NULL
-- witness:
SELECT NULLIF(ROW(1, NULL::int), ROW(1, NULL::int)) AS v;
