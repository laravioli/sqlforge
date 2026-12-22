-- a value typed by its node where the engine falls back (findings2 T3): a CASE whose arms
-- the engine shapes apart, a field of a record a call returns (its OUT parameters)

-- name: case_arms_two_shapes :many
-- expect: NN
-- note: ARRAY(SELECT 1) and ARRAY[2] are both int[], never NULL
SELECT CASE WHEN t.c > 0 THEN ARRAY(SELECT 1) ELSE ARRAY[2] END AS v FROM pz.t t;

-- name: field_of_record_call :many
-- expect: NN NN
-- note: pair_out's p is (2, 'x')
SELECT (domain_casts.pair_out()).a AS a, ((domain_casts.pair_out()).p).x AS x;
