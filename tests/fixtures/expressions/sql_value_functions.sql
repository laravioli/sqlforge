-- the SQL value functions (SQLValueFunction): the date and time ones, CURRENT_USER,
-- SESSION_USER, CURRENT_ROLE, USER and CURRENT_CATALOG are never NULL; CURRENT_SCHEMA is
-- NULL when no schema of the search path exists (ExecEvalSQLValueFunction)

-- name: svf_names :many
-- expect: NN NN NN NN NN
SELECT CURRENT_USER AS cu, SESSION_USER AS su, CURRENT_ROLE AS cr, USER AS u, CURRENT_CATALOG AS cc;

-- name: svf_dates :many
-- expect: NN NN NN
SELECT CURRENT_DATE AS d, LOCALTIMESTAMP(3) AS ts, CURRENT_TIME AS tm;

-- name: svf_current_schema :many
-- expect: ⊤
-- note: NULL when no schema of the session's search path exists, a setting of the session
-- witness: SET LOCAL search_path = no_such_schema
SELECT CURRENT_SCHEMA AS s;

-- name: svf_user_in_from :many
-- expect: NN NN
SELECT a.id, CURRENT_USER AS who FROM pz.a a;
