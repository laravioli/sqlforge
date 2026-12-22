-- a cast to a domain declared NOT NULL, or over one, never gives NULL: PostgreSQL raises
-- instead (CoerceToDomain's NOT NULL check, findings2 T1). A CHECK passes on a NULL
-- search_path: domain_casts

-- name: cast_to_not_null_domain :many
-- expect: NN
-- note: a NULL t.a raises: every row returned has a value
-- witness: INSERT INTO domain_casts.t (id, a) VALUES (1, 1)
SELECT t.a::nn AS v FROM t;

-- name: cast_to_domain_over_not_null :many
-- expect: NN
-- note: over_nn is NOT NULL through nn
-- witness: INSERT INTO domain_casts.t (id, a) VALUES (1, 1)
SELECT t.a::over_nn AS v FROM t;

-- name: cast_to_checked_domain :many
-- expect: ⊤
-- note: VALUE > 0 is NULL on a NULL, which a CHECK lets through
-- witness: INSERT INTO domain_casts.t (id, a) VALUES (1, NULL), (2, 3)
SELECT t.a::checked AS v FROM t WHERE t.a IS NULL OR t.a > 0;

-- name: null_to_not_null_domain :many
-- expect: ⊥
-- note: always raises: no row
SELECT NULL::nn AS v;
