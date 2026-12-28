-- the JSON constructors and IS JSON (findings H.84): JSON_OBJECT and JSON_ARRAY build a value
-- from their arguments, NULL ones too; JSON(x) and JSON_SCALAR(x) are NULL exactly when x is;
-- x IS JSON is NULL when x is, else true or false (ExecEvalJsonConstructor,
-- ExecEvalJsonIsPredicate)

-- name: json_object_array :many
-- expect: NN NN
-- note: a NULL argument becomes a JSON null in the value, never a NULL result
SELECT JSON_OBJECT('a': t.a), JSON_ARRAY(t.a, t.s) FROM pz.t t;

-- name: json_returning :many
-- expect: NN NN
-- note: RETURNING text runs a cast (coercion), read ⊤: a RETURNING type's cast may be a user's function; RETURNING jsonb runs none
SELECT JSON_OBJECT('a': t.a RETURNING text), JSON_ARRAY(t.a RETURNING jsonb) FROM pz.t t;

-- name: json_scalar :many
-- expect: ⊤ NN
-- note: JSON_SCALAR(x) is NULL exactly when x is
SELECT JSON_SCALAR(t.a), JSON_SCALAR(t.c) FROM pz.t t;

-- name: json_parse :many
-- expect: NN ⊤ NN ⊤
-- note: JSON(x) is NULL exactly when x is; WITH UNIQUE KEYS reads x through its JsonValueExpr
SELECT JSON('{"a": 1}'), JSON(CASE WHEN t.a > 0 THEN '{}' END), JSON('{"a": 1}' WITH UNIQUE KEYS), JSON(t.j::text WITH UNIQUE KEYS)
FROM pz.t t;

-- name: json_arrayagg :many
-- expect: ⊤
-- note: an aggregate form: NULL over no row, its func not read here
SELECT JSON_ARRAYAGG(t.a) FROM pz.t t;

-- name: is_json :many
-- expect: NN ⊤ ⊤ NUL
-- note: IS JSON keeps its input's NULL: NULL::text IS JSON is NULL, not false
SELECT t.s2 IS JSON, t.s IS JSON, t.j IS JSON OBJECT, NULL::text IS JSON FROM pz.t t;

-- name: is_json_filter :many
-- expect: NN
-- note: a row the filter keeps has s: IS JSON is NULL on a NULL s, and the filter drops it
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, s) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr, '{"k": 1}')
SELECT t.s FROM pz.t t WHERE t.s IS JSON;

-- name: json_value_inputs :many
-- expect: NUL ⊤ NUL
-- note: JSON_VALUE, JSON_EXISTS on a NULL input are NULL (ExecInitJsonExpr's jumps); on a value, ON EMPTY gives NULL for a missing key
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, j) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr, '{"a": 1}')
SELECT JSON_VALUE(CAST(NULL AS jsonb), '$.a'), JSON_VALUE(t.j, '$.a'), JSON_EXISTS(CAST(NULL AS jsonb), '$') FROM pz.t t;

-- name: json_value_filter :many
-- expect: NN
-- note: a row the filter keeps has j: JSON_VALUE is NULL on a NULL j
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, j) VALUES (1, 1, 'x', true, ROW(1, 'y')::pz.pr, '{"a": 1}')
SELECT t.j FROM pz.t t WHERE JSON_VALUE(t.j, '$.a') IS NOT NULL;
