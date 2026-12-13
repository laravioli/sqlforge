-- casts to user types named like sqlglot's types
-- search_path: shadow, public

-- name: object_isnull :many
-- expect: NUL NUL
-- note: sqlglot reads object as its own type (SG-5); written shadow.object, the engine answers NUL NUL
SELECT s.a, s.s FROM shadow.src s WHERE ROW(s.a, s.s)::object IS NULL;

-- name: list_isnull :many
-- expect: NUL NUL
-- note: sqlglot reads list as its own type (SG-5); written shadow.list, the engine answers NUL NUL
SELECT s.a, s.s FROM shadow.src s WHERE ROW(s.a, s.s)::list IS NULL;

-- name: string_isnull :many
-- expect: NUL
SELECT s.a FROM shadow.src s WHERE ROW(s.a)::string IS NULL;

-- name: variant_isnull :many
-- expect: NUL NUL
-- note: sqlglot reads variant as its own type (SG-5); written shadow.variant, the engine answers NUL NUL
SELECT s.a, s.s FROM shadow.src s WHERE ROW(s.a, s.s)::variant IS NULL;

-- name: quoted_text_isnull :many
-- expect: NUL
SELECT s.a FROM shadow.src s WHERE ROW(s.a)::"Text" IS NULL;

-- name: quoted_string_isnull :many
-- expect: NUL
SELECT s.a FROM shadow.src s WHERE ROW(s.a)::"string" IS NULL;

-- name: cast_syntax_object_isnull :many
-- expect: NUL NUL
-- note: sqlglot reads object as its own type (SG-5); written shadow.object, the engine answers NUL NUL
SELECT s.a, s.s FROM shadow.src s WHERE CAST(ROW(s.a, s.s) AS object) IS NULL;

-- name: object_isnull_value :many
-- expect: NN
SELECT ROW(s.a, s.s)::object IS NULL AS p FROM shadow.src s;

-- name: object_isnotnull :many
-- expect: NN NN
SELECT s.a, s.s FROM shadow.src s WHERE ROW(s.a, s.s)::object IS NOT NULL;

-- name: object_derived_isnull :many
-- expect: NN
-- note: sqlglot reads object as its own type (SG-5); written shadow.object, the engine answers NN
SELECT x.o FROM (SELECT ROW(s.a, s.s)::object AS o FROM shadow.src s) x WHERE x.o IS NULL;

-- name: text_shadowed_isnull :many
-- expect: NUL
SELECT s.a FROM shadow.src s WHERE s.a::text IS NULL;

-- name: int_not_shadowed_isnull :many
-- expect: NUL
SELECT s.a FROM shadow.src s WHERE s.a::int IS NULL;

-- name: qualified_object_isnull :many
-- expect: NUL NUL
SELECT s.a, s.s FROM shadow.src s WHERE ROW(s.a, s.s)::shadow.object IS NULL;

-- name: object_array_isnull :many
-- expect: ⊥
-- note: an ARRAY constructor is never NULL
SELECT s.id FROM shadow.src s WHERE ARRAY[ROW(s.a, s.s)::object]::object[] IS NULL;
