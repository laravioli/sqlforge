-- calls, by their function's strictness and the built-ins file (feature 2): a strict
-- function isn't called on a NULL argument, the call is NULL; called, its NULL is the
-- file's (never, or as its arguments say), else unknown. A cast that runs a function is a
-- call. A subscript of an array or a jsonb is NULL when the container or a subscript is

-- name: lower_length :many
-- expect: NN ⊤ NN
-- note: lower(text) and length(text) are strict, never NULL called
SELECT lower(t.s2), lower(t.s), length(t.s2) FROM pz.t t;

-- name: strict_call_filter :many
-- expect: NN
-- note: a row the filter keeps has s: lower(s) is NULL exactly when s is
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, s) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr, 'X')
SELECT t.s FROM pz.t t WHERE lower(t.s) = 'x';

-- name: concat_never :many
-- expect: NN NN
-- note: concat skips its NULL arguments: never NULL but for a VARIADIC NULL array
SELECT concat(t.s, t.a), concat(t.s) FROM pz.t t;

-- name: concat_variadic :many
-- expect: ⊤ NUL
-- note: concat(VARIADIC a) is NULL when the array is (concat_internal); the engine reads a NULL VARIADIC array as maybe NULL, as format reads it as no argument (truth/v4_fixes)
SELECT concat(VARIADIC t.tarr), concat(VARIADIC NULL::text[]) FROM pz.t t;

-- name: concat_ws_separator :many
-- expect: ⊤ NN
-- note: concat_ws is NULL exactly when its separator is
SELECT concat_ws(t.s, 'a', t.s2), concat_ws(',', t.s, NULL) FROM pz.t t;

-- name: format_string :many
-- expect: NN ⊤
-- note: format is NULL exactly when its format is
SELECT format('%s-%s', t.s, t.a), format(CASE WHEN t.a > 0 THEN '%s' END, 1) FROM pz.t t;

-- name: array_cat_call :many
-- expect: NN ⊤
-- note: array_cat isn't strict: a NULL array is a no-op, NULL when both are
SELECT array_cat(t.arr, ARRAY[1]), array_cat(t.arr, t.arr) FROM pz.t t;

-- name: user_strict_call :many
-- expect: NN
-- note: intro_fn.strict_immutable is strict: a row the filter keeps has a
SELECT t.a FROM pz.t t WHERE intro_fn.strict_immutable(t.a) > 0;

-- name: user_lax_call :many
-- expect: NN ⊤
-- note: lax_stable(c) is c, never NULL; the engine reads no function body: a user's call that isn't strict is unknown
SELECT intro_fn.lax_stable(t.c), intro_fn.lax_stable(t.a) FROM pz.t t;

-- name: casts_running_a_function :many
-- expect: NN NN NN ⊤
-- note: int8(int4), numeric(int4), float8(int4): strict, never NULL called
SELECT t.c::bigint, t.c::numeric, t.c::float8, t.a::bigint FROM pz.t t;

-- name: casts_null_from_values :many
-- expect: NUL NUL
-- note: time(timestamp) is NULL on infinity, int4(jsonb) on a JSON null: from values, so the engine reads them as maybe; a constant's bytes are feature 14
SELECT ('infinity'::timestamp)::time, ('null'::jsonb)::int FROM pz.t t;

-- name: coalesce_numeric_zero :many
-- expect: NN
-- note: the 0 is numeric(0), a call PostgreSQL writes: never NULL
SELECT COALESCE(t.n, 0) FROM pz.t t;

-- name: default_argument :many
-- expect: NN
-- note: jsonb_set(j, path, value) gets its fourth argument from its default (true); strict, never NULL called
SELECT jsonb_set(t.j, '{a}', '1') FROM pz.t t WHERE t.j IS NOT NULL;

-- name: array_subscript_filter :many
-- expect: NN
-- note: arrays fetch strictly: a NULL arr gives a NULL arr[1], which the filter rejects
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, arr) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr, '{1}')
SELECT t.arr FROM pz.t t WHERE t.arr[1] = 1;

-- name: array_subscript_values :many
-- expect: ⊤ NUL
-- note: a NULL subscript gives NULL; an element out of bounds, or a NULL one, too
SELECT t.arr[1], t.arr[NULL::int] FROM pz.t t;

-- name: jsonb_subscript_filter :many
-- expect: NN
-- note: jsonb fetches strictly: j['k'] is NULL when j is
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, j) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr, '{"k": 1}')
SELECT t.j FROM pz.t t WHERE t.j['k'] IS NOT NULL;

-- name: record_array_subscript_filter :many
-- expect: NN
-- note: record[] is a pseudo-type, but an array by PostgreSQL's test (IsTrueArrayType): it fetches strictly. array_agg over no row is NULL, and a NULL array gives a NULL a[1], which the filter rejects
-- witness: INSERT INTO pz.t (id, c, s2, g, rn) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr)
SELECT s.a FROM (SELECT array_agg(ROW(t.id, t.s2)) AS a FROM pz.t t) s WHERE s.a[1] IS NOT NULL;
