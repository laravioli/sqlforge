-- user composites named like sqlglot's types
-- search_path: shadow, public

-- name: sh_object :many
-- expect: NN
SELECT s.x FROM (SELECT ROW(NULL, NULL)::object AS x) s WHERE s.x IS NULL;

-- name: sh_object_direct :many
-- expect: NN
SELECT ROW(NULL, NULL)::object IS NULL AS b;

-- name: sh_string :many
-- expect: NN
SELECT s.x FROM (SELECT ROW(NULL)::string AS x) s WHERE s.x IS NULL;

-- name: sh_text_quoted :many
-- expect: NN
SELECT s.x FROM (SELECT ROW(NULL)::"Text" AS x) s WHERE s.x IS NULL;

-- name: sh_variant :many
-- expect: NN
SELECT s.x FROM (SELECT ROW(NULL, NULL)::variant AS x) s WHERE s.x IS NULL;

-- name: sh_list :many
-- expect: NN
SELECT s.x FROM (SELECT ROW(NULL, NULL)::list AS x) s WHERE s.x IS NULL;

-- name: sh_list_row :many
-- expect: ⊤
SELECT l.y FROM list l WHERE l::list IS NULL OR l.y IS NULL OR true;

-- name: sh_qualified :many
-- expect: NN
SELECT s.x FROM (SELECT ROW(NULL, NULL)::shadow.object AS x) s WHERE s.x IS NULL;

-- name: sh_tinyint :many
-- expect: NN
SELECT s.id::tinyint FROM src s;

-- name: sh_datetime :many
-- expect: ⊥
SELECT x.t FROM (SELECT now()::datetime AS t) x WHERE x.t IS NULL;
