-- VALUES, the rewrite of step 4a (2026-12-12, the user's answers): one type per column over all
-- rows, as PostgreSQL's transformValuesClause (select_common_type), where a UNION chain types
-- pair by pair; an aggregate in a row is an outer query's (check_agglevels_and_constraints,
-- parse_agg.c: PostgreSQL refuses one of the VALUES' own level) and makes that query an
-- aggregate one, which the engine can't see yet (findings A.2): refused until then.
-- users: id NN, name NN, email ⊤, age ⊤. posts: tags ⊤ (text[]). postal: (street, city, zip).

-- name: vr_composite_after_nulls :many
-- expect: NN
-- note: the column is a postal (PostgreSQL: pg_typeof), not two NULLs typed text then a postal
SELECT (v.c).city FROM (VALUES (NULL), (NULL), (ROW('s', 'c', 'z')::postal)) AS v(c) WHERE v.c IS NOT NULL;

-- name: vr_composite_after_nulls_fields :many
-- expect: NUL
-- note: street is set in the third row only, where zip is NULL
SELECT (v.c).zip FROM (VALUES (NULL), (NULL), (ROW('s', 'c', NULL)::postal)) AS v(c) WHERE (v.c).street IS NOT NULL;

-- name: vr_composite_after_nulls_all :many
-- expect: ⊤
SELECT (v.c).city FROM (VALUES (NULL), (NULL), (ROW('s', 'c', 'z')::postal)) AS v(c);

-- name: vr_array_after_nulls :many
-- expect: NN
-- note: the column is a text[] (PostgreSQL: pg_typeof), its IS NOT NULL the value's
SELECT v.t FROM posts p, LATERAL (VALUES (NULL), (NULL), (p.tags)) AS v(t) WHERE v.t IS NOT NULL;

-- name: vr_outer_aggregate :many
-- expect: NN
-- note: count(u.id) is the outer query's: one row, 0, on no input
SELECT (VALUES (count(u.id))) AS n FROM users u WHERE false;

-- name: vr_outer_aggregate_filter :many
-- expect: NN
-- note: FILTER names the outer column: the outer query's aggregate
SELECT (VALUES (count(*) FILTER (WHERE u.id > 0))) AS n FROM users u WHERE false;

-- name: vr_outer_aggregate_array :many
-- expect: NN
-- note: an outer column inside a subquery of the arguments counts (check_agg_arguments_walker)
SELECT (VALUES (count(ARRAY(SELECT u.id)))) AS n FROM users u WHERE false;

-- name: vr_outer_json_arrayagg :many
-- expect: NUL
-- note: one row on no input, JSON_ARRAYAGG of nothing is NULL
SELECT (VALUES (json_arrayagg(u.id))) AS j FROM users u WHERE false;

-- name: vr_call_without_column :many
-- expect: NN
-- note: a call naming no column can't be an outer aggregate (one of the VALUES' level is refused)
SELECT v.t FROM users u, LATERAL (VALUES (now())) AS v(t);

-- name: vr_function_of_column :many
-- expect: NN
-- note: lower is no aggregate, but the tree doesn't say which calls are: refused, sound
SELECT (VALUES (lower(u.name))) AS n FROM users u;
