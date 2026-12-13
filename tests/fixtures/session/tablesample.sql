-- TABLESAMPLE reads a sample of its table's rows, so every claim on the table holds on the
-- sample. Every sample here is REPEATABLE or 100%.

-- name: ts_columns :many
-- expect: NN NN ⊤
SELECT u.id, u.name, u.bio FROM users u TABLESAMPLE SYSTEM (100);

-- name: ts_bernoulli_repeatable :many
-- expect: NN ⊤
SELECT o.user_id, o.total FROM orders o TABLESAMPLE BERNOULLI (50) REPEATABLE (7);

-- name: ts_where :many
-- expect: NN
SELECT u.bio FROM users u TABLESAMPLE BERNOULLI (100) REPEATABLE (1) WHERE u.bio IS NOT NULL;

-- name: ts_sample_padded :many
-- expect: NN ⊤
-- note: the sample may drop the partner: the right side is padded
SELECT u.id, o.id FROM users u LEFT JOIN orders o TABLESAMPLE SYSTEM (50) REPEATABLE (3) ON o.user_id = u.id;

-- name: ts_sample_preserved :many
-- expect: NN ⊤
SELECT u.id, o.id FROM users u TABLESAMPLE SYSTEM (50) REPEATABLE (3) LEFT JOIN orders o ON o.user_id = u.id;

-- name: ts_no_alias :many
-- expect: NN
-- note: written without alias, the table keeps its own name
SELECT users.name FROM users TABLESAMPLE SYSTEM (100);

-- name: ts_whole_row :many
-- expect: NN
SELECT u FROM users u TABLESAMPLE SYSTEM (100);

-- name: ts_in_exists :many
-- expect: NN
SELECT u.id FROM users u WHERE EXISTS (SELECT 1 FROM orders o TABLESAMPLE SYSTEM (100) WHERE o.user_id = u.id);

-- name: ts_in_with :many
-- expect: NN ⊤
WITH s AS (SELECT u.id, u.bio FROM users u TABLESAMPLE SYSTEM (100)) SELECT s.id, s.bio FROM s;

-- name: ts_parameter :many
-- expect: NN
-- params: 50
-- note: the percentage is a parameter: the engine doesn't read the sample's arguments
SELECT u.name FROM users u TABLESAMPLE BERNOULLI (:p1) REPEATABLE (2);
