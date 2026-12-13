-- user aggregates
-- written for the functions / aggregates / windows / arrays update; every answer was checked
-- against PostgreSQL's rows on random data sets (see the report)
-- search_path: fx, app, public

-- name: a_user_cnt :many
-- expect: NN
-- note: a user aggregate: the engine reads no aggregate definition
SELECT cnt(x.a) FROM pz.t1 x GROUP BY x.b;

-- name: a_user_median :many
-- expect: ⊤
SELECT median(o.total) FROM app.orders o GROUP BY o.user_id;
