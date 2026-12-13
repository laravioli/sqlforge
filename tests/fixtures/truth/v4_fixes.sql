-- conditions for the fixes of the v4 update (one query per fetch), each found by your fuzzers
-- each constant condition P is checked as three queries: SELECT 1 AS c WHERE P,
-- ... WHERE NOT (P) and ... WHERE (P) IS NULL. The query of PostgreSQL's value of P
-- returns its one row (expect NN), the two others none (expect ⊥)

-- name: v4_format_variadic_null_true :many
-- expect: ⊥
-- note: format(f, VARIADIC NULL) reads the NULL array as no argument: f itself, not NULL
SELECT 1 AS c WHERE format('abc', VARIADIC NULL::int[]) IS NULL;

-- name: v4_format_variadic_null_false :many
-- expect: NN
-- note: format(f, VARIADIC NULL) reads the NULL array as no argument: f itself, not NULL
SELECT 1 AS c WHERE NOT (format('abc', VARIADIC NULL::int[]) IS NULL);

-- name: v4_format_variadic_null_null :many
-- expect: ⊥
-- note: format(f, VARIADIC NULL) reads the NULL array as no argument: f itself, not NULL
SELECT 1 AS c WHERE (format('abc', VARIADIC NULL::int[]) IS NULL) IS NULL;

-- name: v4_concat_ws_variadic_null_true :many
-- expect: NN
-- note: concat_ws(s, VARIADIC NULL) is NULL: the fix above keeps it
SELECT 1 AS c WHERE concat_ws(',', VARIADIC NULL::text[]) IS NULL;

-- name: v4_concat_ws_variadic_null_false :many
-- expect: ⊥
-- note: concat_ws(s, VARIADIC NULL) is NULL: the fix above keeps it
SELECT 1 AS c WHERE NOT (concat_ws(',', VARIADIC NULL::text[]) IS NULL);

-- name: v4_concat_ws_variadic_null_null :many
-- expect: ⊥
-- note: concat_ws(s, VARIADIC NULL) is NULL: the fix above keeps it
SELECT 1 AS c WHERE (concat_ws(',', VARIADIC NULL::text[]) IS NULL) IS NULL;
