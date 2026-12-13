-- x IS NOT TRUE / x IS NOT FALSE

-- name: negate_000 :many
-- expect: ⊤
SELECT t1.a FROM pz.t1 WHERE (t1.bo IS NOT TRUE);

-- name: negate_000_value :many
-- expect: NN
SELECT (t1.bo IS NOT TRUE) AS c FROM pz.t1;

-- name: negate_001 :many
-- expect: ⊤
SELECT t1.a FROM pz.t1 WHERE (t1.bo IS NOT FALSE);

-- name: negate_001_value :many
-- expect: NN
SELECT (t1.bo IS NOT FALSE) AS c FROM pz.t1;

-- name: negate_002 :many
-- expect: ⊤
SELECT t1.a FROM pz.t1 WHERE (t1.a > 0 IS NOT TRUE);

-- name: negate_002_value :many
-- expect: NN
SELECT (t1.a > 0 IS NOT TRUE) AS c FROM pz.t1;

-- name: negate_003 :many
-- expect: ⊤
SELECT t1.a FROM pz.t1 WHERE (t1.a > 0 IS NOT FALSE);

-- name: negate_003_value :many
-- expect: NN
SELECT (t1.a > 0 IS NOT FALSE) AS c FROM pz.t1;
