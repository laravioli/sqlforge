-- built-ins that give NULL from values: # (also the intersection of geometric types), path + path,
-- an infinite timestamp cast to time or timetz. Found during the pglast switch (2026-12-07), where
-- infer's rules claimed NN for every one of them; each answer checked on PostgreSQL 16 and 18

-- name: bn_lseg_meet :many
-- expect: NUL
-- note: two segments that don't meet: # gives NULL. The engine takes # as maybe NULL
SELECT '[(0,0),(1,1)]'::lseg # '[(2,0),(3,1)]'::lseg AS x;

-- name: bn_box_meet :many
-- expect: NUL
SELECT '((0,0),(1,1))'::box # '((2,2),(3,3))'::box AS x;

-- name: bn_line_meet :many
-- expect: NUL
-- note: parallel lines
SELECT '{1,-1,0}'::line # '{1,-1,1}'::line AS x;

-- name: bn_int_xor :many
-- expect: NN NN
-- note: integer XOR is never NULL, but # may be an intersection: the precision given up
SELECT 5 # 3 AS x, t.id # t.c AS y FROM pz.t t;

-- name: bn_path_plus :many
-- expect: NUL
-- note: a known gap: path + path is NULL when a path is closed, and the engine takes + as strict
-- (it doesn't know the operands' types). Its soundness test fails on purpose
SELECT '((0,0),(1,1),(2,0))'::path + '[(0,0),(1,1)]'::path AS x;

-- name: bn_infinity_time :many
-- expect: NUL NUL NUL
-- note: an infinite timestamp cast to time or timetz is NULL (timestamp_time)
SELECT 'infinity'::timestamp::time AS a, '-infinity'::timestamptz::time AS b,
       'infinity'::timestamptz::timetz AS c;

-- name: bn_time_constants :many
-- expect: NN NN NN
-- note: a string constant is read by time's input function; a date stays a value at infinity
SELECT '12:00'::time AS a, '12:00+02'::timetz AS b, 'infinity'::timestamp::date AS c;

-- name: bn_time_columns :many
-- expect: NN ⊤ ⊤
-- note: a timestamp column may hold infinity (the data sets do)
SELECT e.id, e.happened_at::time AS t, e.happened_at::timetz AS tz FROM app.events e;
