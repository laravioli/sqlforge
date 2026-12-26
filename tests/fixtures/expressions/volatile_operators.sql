-- an operator or a call may run a volatile function (findings H.80): read twice, in a filter
-- then in the select list, it may answer differently. One declared stable or immutable is
-- taken at its word, as PostgreSQL's planner takes it (contain_volatile_functions): no
-- operator of PostgreSQL's own is volatile (pg_operator, pg_proc.provolatile)

-- name: volatile_operator :many
-- expect: ⊤
-- note: true in the filter, then maybe false in the CASE, whose call is another
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) SELECT i, 1, 'x', true, ROW(1, 'y')::pz.pr FROM generate_series(1, 6) i
SELECT CASE WHEN NOT t.id OPERATOR(volatile_ops.<~>) t.c THEN NULL ELSE 1 END AS r
FROM pz.t t WHERE t.id OPERATOR(volatile_ops.<~>) t.c;

-- name: volatile_operator_any :many
-- expect: ⊤
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) SELECT i, 1, 'x', true, ROW(1, 'y')::pz.pr FROM generate_series(1, 6) i
SELECT CASE WHEN NOT t.id OPERATOR(volatile_ops.<~>) ANY (ARRAY[t.c]) THEN NULL ELSE 1 END AS r
FROM pz.t t WHERE t.id OPERATOR(volatile_ops.<~>) ANY (ARRAY[t.c]);

-- name: volatile_operand :many
-- expect: ⊤
-- note: PostgreSQL's own = on a side that a volatile operator gives
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) SELECT i, 1, 'x', true, ROW(1, 'y')::pz.pr FROM generate_series(1, 6) i
SELECT CASE WHEN NOT (t.id OPERATOR(volatile_ops.<+>) t.c) = 1 THEN NULL ELSE 1 END AS r
FROM pz.t t WHERE (t.id OPERATOR(volatile_ops.<+>) t.c) = 1;

-- name: volatile_operand_nullif :many
-- expect: ⊤
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) SELECT i, 1, 'x', true, ROW(1, 'y')::pz.pr FROM generate_series(1, 6) i
SELECT NULLIF(t.id OPERATOR(volatile_ops.<+>) t.c, 1) AS r
FROM pz.t t WHERE (t.id OPERATOR(volatile_ops.<+>) t.c) = 1;

-- name: own_operator :many
-- expect: NN
-- note: LIKE is PostgreSQL's own: one answer for both reads
SELECT CASE WHEN NOT t.s2 LIKE '%' THEN NULL ELSE 1 END AS r FROM pz.t t WHERE t.s2 LIKE '%';

-- name: immutable_operator :many
-- expect: NN
-- note: a user's operator on int4ge, which is immutable: one answer for both reads
SELECT CASE WHEN NOT t.id OPERATOR(intro_cmp.~~~) t.c THEN NULL ELSE 1 END AS r
FROM pz.t t WHERE t.id OPERATOR(intro_cmp.~~~) t.c;

-- name: numeric_literal :many
-- expect: NN
-- note: the literal is a call PostgreSQL writes, numeric(100), immutable: one answer for both reads (H.81)
SELECT CASE WHEN NOT t.n >= 100 THEN NULL ELSE 1 END AS r FROM pz.t t WHERE t.n >= 100;

-- name: stable_call :many
-- expect: NN
-- note: now() is stable: one answer within the statement
SELECT CASE WHEN NOT t.ts < now() THEN NULL ELSE 1 END AS r FROM pz.t1 t WHERE t.ts < now();

-- name: volatile_call :many
-- expect: ⊤
-- note: random() is volatile: true in the filter, maybe false in the CASE, whose call is another
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) SELECT i, 1, 'x', true, ROW(1, 'y')::pz.pr FROM generate_series(1, 60) i
SELECT CASE WHEN NOT random() < 0.5 THEN NULL ELSE 1 END AS r FROM pz.t t WHERE random() < 0.5;

-- name: immutable_user_call :many
-- expect: NN
-- note: a user's function declared immutable is taken at its word
SELECT CASE WHEN NOT intro_fn.strict_immutable(t.a) > 0 THEN NULL ELSE 1 END AS r
FROM pz.t t WHERE intro_fn.strict_immutable(t.a) > 0;
