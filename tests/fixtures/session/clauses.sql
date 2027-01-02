-- GROUP BY / HAVING / LIMIT: scalar subqueries that always have a row, LATERAL, outer aggregates
-- written for the functions / aggregates / windows / arrays update; every answer was checked
-- against PostgreSQL's rows on random data sets (see the report)

-- name: l_count_sub :many
-- expect: NN NN
SELECT u.id, (SELECT count(*) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: l_count_sub_offset :many
-- expect: NUL
-- note: count(*) without GROUP BY gives one row, which OFFSET 1 skips: the subquery has no row, so it is NULL (corrected 2026-12-17, was ⊤)
SELECT (SELECT count(*) FROM orders o WHERE o.user_id = u.id OFFSET 1) FROM users u;

-- name: l_count_sub_limit_param :many
-- expect: ⊤
-- witness:
-- witness_params: 1
-- params: 0
SELECT (SELECT count(*) FROM orders o LIMIT :p1);

-- name: l_count_sub_limit_1 :many
-- expect: NN
-- note: this engine: an aggregate's one row under LIMIT may be dropped for it
SELECT (SELECT count(*) FROM orders o LIMIT 1);

-- name: l_fn_063 :many
-- expect: ⊤
SELECT (SELECT count(*) FROM orders o HAVING count(*) > 0);

-- name: l_fn_072 :many
-- expect: NN ⊤
SELECT u.id, (SELECT max(o.total) FROM orders o WHERE o.user_id = u.id LIMIT 1) FROM users u;

-- name: l_fn_066 :many
-- expect: NN ⊤
SELECT u.id, (SELECT o.total FROM orders o WHERE o.user_id = u.id ORDER BY o.id LIMIT 1) FROM users u;

-- name: l_arr_048 :many
-- expect: NN[NN]
SELECT ARRAY(SELECT o.user_id FROM orders o);

-- name: l_lateral_count :many
-- expect: NN NN
SELECT u.id, c.n FROM users u LEFT JOIN LATERAL (SELECT count(*) AS n FROM orders o WHERE o.user_id = u.id) c ON true;

-- name: l_lateral_limit :many
-- expect: NN ⊤
SELECT u.id, c.t FROM users u LEFT JOIN LATERAL (SELECT o.total AS t FROM orders o WHERE o.user_id = u.id LIMIT 1) c ON true;

-- name: l_fetch_first :many
-- expect: NN
SELECT o.id FROM orders o FETCH FIRST 3 ROWS ONLY;

-- name: l_outer_aggregate :many
-- expect: NUL
-- note: an aggregate of outer columns belongs to the outer query (4.2.7): the tree places it there (Aggref.agglevelsup 1)
SELECT (SELECT max(t.i)) FROM ext.t t WHERE t.s2 IS NULL;

-- name: l_outer_aggregate_sublink :many
-- expect: NN
-- note: the outer query's max holds a subquery: PostgreSQL plans it at the outer level, where the aggregate moves (build_subplan)
SELECT (SELECT max(t.a + (SELECT t.a))) FROM (VALUES (1), (NULL::int)) t(a);

-- name: l_exists_count :many
-- expect: NN
SELECT u.id FROM users u WHERE EXISTS (SELECT count(*) FROM orders o WHERE o.user_id = u.id);
