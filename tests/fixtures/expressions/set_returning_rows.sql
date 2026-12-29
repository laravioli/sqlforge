-- a set-returning built-in's rows: the columns none of them has NULL, as the built-ins file
-- says. The generator reads the functions that give one value per call (generate_series,
-- regexp_split_to_table); the hand file the others, their rows in a tuplestore or of a row
-- type (jsonb_each, pg_get_keywords)

-- name: generate_series_rows :many
-- expect: NN
SELECT g FROM generate_series(1, 3) AS g;

-- name: generate_series_select_list :many
-- expect: NN
SELECT generate_series(1, 3) AS g;

-- name: unnest_element :many
-- expect: ⊤
-- note: an element may be NULL (SRF_RETURN_NEXT_NULL)
SELECT x FROM unnest(ARRAY[1, NULL]) AS x;

-- name: jsonb_each_columns :many
-- expect: NN NN
-- note: a JSON null is a jsonb value, not an SQL NULL
SELECT e.key, e.value FROM jsonb_each('{"a": null, "b": 1}') AS e;

-- name: jsonb_each_text_value :many
-- expect: NN ⊤
-- note: in text mode a JSON null is an SQL NULL
SELECT e.key, e.value FROM jsonb_each_text('{"a": null, "b": 1}') AS e;

-- name: jsonb_array_elements_rows :many
-- expect: NN
SELECT v FROM jsonb_array_elements('[null, 1]') AS v;

-- name: jsonb_array_elements_text_rows :many
-- expect: ⊤
SELECT v FROM jsonb_array_elements_text('[null, 1]') AS v;

-- name: json_each_columns :many
-- expect: NN NN
SELECT e.key, e.value FROM json_each('{"a": null}') AS e;

-- name: regexp_split_rows :many
-- expect: NN
SELECT s FROM regexp_split_to_table('a,,b', ',') AS s;

-- name: keywords :many
-- expect: NN NN NN
-- note: the word, barelabel and baredesc are always set
SELECT w.word, w.barelabel, w.baredesc FROM pg_get_keywords() AS w;

-- name: tsvector_lexemes :many
-- expect: NN ⊤
-- note: a stripped lexeme has no positions
SELECT t.lexeme, t.positions FROM unnest(strip('a:1 b'::tsvector) || 'c:2'::tsvector) AS t;

-- name: from_call_beside_select_calls :many
-- expect: NN ⊤ NN
-- note: g's call runs in FROM, apart from the select list's two, which run side by side:
-- unnest(ARRAY[1]) runs out on the second row, g never
SELECT g, unnest(ARRAY[1]) AS a, unnest(ARRAY[1, 2]) AS b FROM generate_series(1, 2) AS g;

-- name: select_list_out_key :many
-- expect: NN
-- note: jsonb_each_text's row is its OUT columns (key, value): the key is never NULL
SELECT (jsonb_each_text('{"a": null}'::jsonb)).key AS k;

-- name: select_list_out_value :many
-- expect: NUL
-- note: the value of a JSON null in text mode is an SQL NULL: the rule names only the key
SELECT (jsonb_each_text('{"a": null}'::jsonb)).value AS v;
