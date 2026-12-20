-- a cast through text (CoerceViaIO: the argument's output function, then the type's input
-- function) is NULL exactly when its argument is: the executor takes no NULL from the
-- functions, and a text the input function refuses raises (EEOP_IOCOERCE). An array's cast
-- (ArrayCoerceExpr) is NULL exactly when the array is (ExecEvalArrayCoerce)

-- name: io_int_to_text :many
-- expect: NN ⊤
-- note: int to text has no cast function: an I/O cast, NULL only from a NULL
SELECT t.c::text AS c, t.a::text AS a FROM pz.t t;

-- name: io_text_back_to_int :many
-- expect: NN
-- note: two I/O casts; c's text is always a valid int, so the second never raises
SELECT t.c::text::int AS back FROM pz.t t;

-- name: io_row_enum_to_text :many
-- expect: NN ⊤
-- note: a row (record_out) and an enum written as text (a boolean is not: text(boolean) is
-- a cast function, a call)
SELECT t.rn::text AS row_text, t.m::text AS mood_text FROM pz.t t;

-- name: io_null_constant :many
-- expect: NUL
-- note: the NULL integer constant cast through text is still NULL
SELECT NULL::int::text AS n;

-- name: io_array_to_text :many
-- expect: ⊤ NN
SELECT t.arr::text AS arr, ARRAY[t.c]::text AS built FROM pz.t t;

-- name: array_cast :many
-- expect: NN ⊤
-- note: text[] to varchar[] and int[] to bigint[] cast each element; the array is NULL only
-- when it was
SELECT tm.tags::varchar[] AS tags, tm.ids::bigint[] AS ids FROM public.teams tm;

-- name: io_cast_in_subquery :many
-- expect: NN
SELECT x.c FROM (SELECT t.id::text AS c FROM pz.t t) x;
