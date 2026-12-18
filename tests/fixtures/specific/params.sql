-- the :name parameters of a statement, as sqlforge rewrites them for every driver
-- (SQL.transform() and sqlforge/params.py; test_params.py). The rules are the user's decision A1:
-- a colon starts a parameter when a name follows it immediately and it is not glued on its left to
-- the end of a value (a word, a number, a closing quote, ')' or ']') nor to the '[' of a subscript
-- (a '[' right after a value; ARRAY's '[' is not one). Otherwise it is PostgreSQL's own colon (a
-- slice a[lo:hi], a JSON pair json_object('k' : v)) and stays as written. Nothing inside a
-- string, a comment or a quoted name is a parameter; '::' and ':=' are tokens of their own. The
-- driver writes $1, $2... numbered by first use, and refuses $1 written by hand and a name the
-- generated function can't take.
--
-- `-- rewrite:` is the text the driver must give ('\n' a line break). A table of the rules is a
-- VALUES list naming the columns the statement reads, so that each statement also runs the
-- general tests. `-- refused: rewrite` (with the driver's `-- error:`) and `-- refused: prepare`
-- (a parameter written against the rules: PostgreSQL refuses what the driver writes, never
-- another query) are the queries wrong on purpose.

-- parameters: a name right after the colon, nothing on its left that ends a value

-- name: plain :many
-- expect: NN
-- rewrite: SELECT * FROM (VALUES (1)) AS t(id) WHERE id = $1
SELECT * FROM (VALUES (1)) AS t(id) WHERE id = :id;

-- name: used_twice :many
-- expect: NN NN NN
-- rewrite: SELECT * FROM (VALUES (1, 2, 3)) AS t(id, parent, x) WHERE id = $1 OR parent = $1 AND x = $2
SELECT * FROM (VALUES (1, 2, 3)) AS t(id, parent, x) WHERE id = :id OR parent = :id AND x = :x;

-- name: glued_to_operator :many
-- expect: NN
-- rewrite: SELECT * FROM (VALUES (1)) AS t(id) WHERE id=$1
SELECT * FROM (VALUES (1)) AS t(id) WHERE id=:id;

-- name: after_newline :many
-- expect: NN
-- rewrite: SELECT * FROM (VALUES (1)) AS t(id) WHERE id =\n$1
SELECT * FROM (VALUES (1)) AS t(id) WHERE id =
:id;

-- name: parenthesis :many
-- expect: ⊤
-- rewrite: SELECT ($1)
SELECT (:x);

-- name: glued_to_comma :many
-- expect: ⊤
-- rewrite: SELECT repeat($1,$2)
SELECT repeat(:a,:b);

-- name: prefix_operator :many
-- expect: ⊤
-- note: the cast gives $1 a type: PostgreSQL can't choose a prefix - for an unknown
-- rewrite: SELECT -$1::int
SELECT -:x::int;

-- name: operator_after :many
-- expect: ⊤
-- rewrite: SELECT $1+1
SELECT :x+1;

-- name: after_comment :many
-- expect: ⊤
-- rewrite: SELECT /* c */$1
SELECT /* c */:x;

-- name: keyword_then_space :many
-- expect: NN
-- rewrite: SELECT * FROM (VALUES (1)) AS t(id) LIMIT $1
SELECT * FROM (VALUES (1)) AS t(id) LIMIT :n;

-- name: keyword_name :many
-- expect: NN
-- rewrite: SELECT * FROM (VALUES (1)) AS t(id) WHERE id = $1
SELECT * FROM (VALUES (1)) AS t(id) WHERE id = :limit;

-- name: keyword_name_user :many
-- expect: NN
-- rewrite: SELECT * FROM (VALUES (1)) AS t(u) WHERE u = $1
SELECT * FROM (VALUES (1)) AS t(u) WHERE u = :user;

-- name: cast_parameter :many
-- expect: ⊤
-- rewrite: SELECT $1::int
SELECT :x::int;

-- name: named_argument_parameter :many
-- expect: ⊤
-- note: make_interval is STRICT: NULL when :days is
-- rewrite: SELECT make_interval(days := $1)
SELECT make_interval(days := :x);

-- name: non_ascii :many
-- expect: NN ⊤
-- note: characters, not bytes
-- rewrite: SELECT 'été' AS été, $1
SELECT 'été' AS été, :x;

-- name: non_ascii_name :many
-- expect: ⊤
-- rewrite: SELECT $1
SELECT :été;

-- name: parameter_then_empty_string :many
-- expect: ⊤ NN
-- rewrite: SELECT $1, ''
SELECT :x, '';

-- name: parameter_then_empty_string_compared :many
-- expect: NN NN
-- rewrite: SELECT * FROM (VALUES (1, 'x')) AS t(a, b) WHERE a = $1 AND b <> ''
SELECT * FROM (VALUES (1, 'x')) AS t(a, b) WHERE a = :a AND b <> '';

-- ARRAY's '[' is not a subscript's

-- name: array :many
-- expect: NN[⊤]
-- rewrite: SELECT ARRAY[$1, $2]
SELECT ARRAY[:x, :y];

-- name: array_lowercase :many
-- expect: NN[⊤]
-- rewrite: SELECT array[$1]
SELECT array[:x];

-- name: array_space :many
-- expect: NN[⊤]
-- rewrite: SELECT ARRAY [$1]
SELECT ARRAY [:x];

-- name: array_nested :many
-- expect: NN[⊤]
-- rewrite: SELECT ARRAY[[$1, $2], [$3, $4]]
SELECT ARRAY[[:a, :b], [:c, :d]];

-- parameters in a subscript: parentheses or a space after '['

-- name: element_parenthesis :many
-- expect: ⊤
-- rewrite: SELECT a[($1)] FROM (VALUES (ARRAY[1, 2])) AS t(a)
SELECT a[(:i)] FROM (VALUES (ARRAY[1, 2])) AS t(a);

-- name: element_space :many
-- expect: ⊤
-- rewrite: SELECT a[ $1] FROM (VALUES (ARRAY[1, 2])) AS t(a)
SELECT a[ :i] FROM (VALUES (ARRAY[1, 2])) AS t(a);

-- name: slice_up_to_parameter :many
-- expect: ⊤[NN]
-- note: a NULL bound makes the slice NULL
-- rewrite: SELECT a[: $1] FROM (VALUES (ARRAY[1, 2])) AS t(a)
SELECT a[: :hi] FROM (VALUES (ARRAY[1, 2])) AS t(a);

-- name: slice_of_parameters :many
-- expect: ⊤[NN]
-- note: a NULL bound makes the slice NULL
-- rewrite: SELECT a[($1):($2)] FROM (VALUES (ARRAY[1, 2])) AS t(a)
SELECT a[(:lo):(:hi)] FROM (VALUES (ARRAY[1, 2])) AS t(a);

-- name: slice_cast_parameter :many
-- expect: ⊤[NN]
-- note: a NULL bound makes the slice NULL
-- rewrite: SELECT a[($1)::int:hi] FROM (VALUES (ARRAY[1, 2], 2)) AS t(a, hi)
SELECT a[(:lo)::int:hi] FROM (VALUES (ARRAY[1, 2], 2)) AS t(a, hi);

-- name: keyword_in_brackets :many
-- expect: NN
-- note: a NULL :p1 makes LIKE NULL: the CASE takes its ELSE, 2
-- rewrite: SELECT (ARRAY[1, 2])[CASE WHEN 'a' LIKE $1 THEN 1 ELSE 2 END]
SELECT (ARRAY[1, 2])[CASE WHEN 'a' LIKE :p THEN 1 ELSE 2 END];

-- PostgreSQL's colon, glued to the end of a value: slices and JSON pairs stay as written

-- name: slice :many
-- expect: NN[NN]
-- rewrite: SELECT a[lo:hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi)
SELECT a[lo:hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi);

-- name: slice_of_numbers :many
-- expect: NN[NN]
-- rewrite: SELECT a[1:2] FROM (VALUES (ARRAY[1, 2])) AS t(a)
SELECT a[1:2] FROM (VALUES (ARRAY[1, 2])) AS t(a);

-- name: slice_keyword_column :many
-- expect: NN[NN]
-- rewrite: SELECT a[name:hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, name, hi)
SELECT a[name:hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, name, hi);

-- name: slice_col_name_keyword :many
-- expect: NN[NN]
-- rewrite: SELECT a[int:hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, int, hi)
SELECT a[int:hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, int, hi);

-- name: slice_quoted_name :many
-- expect: NN[NN]
-- rewrite: SELECT a["lo":hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi)
SELECT a["lo":hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi);

-- name: slice_after_parenthesis :many
-- expect: NN[NN]
-- rewrite: SELECT a[(lo):hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi)
SELECT a[(lo):hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi);

-- name: slice_space_after :many
-- expect: NN[NN]
-- rewrite: SELECT a[lo: hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi)
SELECT a[lo: hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi);

-- name: slice_spaces :many
-- expect: NN[NN]
-- rewrite: SELECT a[lo : hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi)
SELECT a[lo : hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi);

-- name: json_string_key :many
-- expect: NN
-- rewrite: SELECT json_object('k':v) FROM (VALUES (1)) AS t(v)
SELECT json_object('k':v) FROM (VALUES (1)) AS t(v);

-- name: json_spaces :many
-- expect: NN
-- rewrite: SELECT json_object('k' : v) FROM (VALUES (1)) AS t(v)
SELECT json_object('k' : v) FROM (VALUES (1)) AS t(v);

-- name: json_keyword_key :many
-- expect: NN
-- rewrite: SELECT json_object(name:v) FROM (VALUES ('k', 1)) AS t(name, v)
SELECT json_object(name:v) FROM (VALUES ('k', 1)) AS t(name, v);

-- name: json_cast_key :many
-- expect: NN
-- rewrite: SELECT json_object('k'::text:v) FROM (VALUES (1)) AS t(v)
SELECT json_object('k'::text:v) FROM (VALUES (1)) AS t(v);

-- PostgreSQL's colon, glued to the '[' of a subscript: a slice from the start

-- name: slice_from_start :many
-- expect: NN[NN]
-- rewrite: SELECT a[:hi] FROM (VALUES (ARRAY[1, 2], 2)) AS t(a, hi)
SELECT a[:hi] FROM (VALUES (ARRAY[1, 2], 2)) AS t(a, hi);

-- name: slice_from_start_space :many
-- expect: NN[NN]
-- rewrite: SELECT a[: hi] FROM (VALUES (ARRAY[1, 2], 2)) AS t(a, hi)
SELECT a[: hi] FROM (VALUES (ARRAY[1, 2], 2)) AS t(a, hi);

-- name: slice_after_subscript :many
-- expect: NN[⊥]
-- note: with a slice, a[1] reads as a[1:1]: two dimensions on a one-dimensional array give an empty array
-- rewrite: SELECT a[1][:hi] FROM (VALUES (ARRAY[1, 2], 2)) AS t(a, hi)
SELECT a[1][:hi] FROM (VALUES (ARRAY[1, 2], 2)) AS t(a, hi);

-- name: slice_of_expression :many
-- expect: NN[NN]
-- rewrite: SELECT (ARRAY[1, 2])[:hi] FROM (VALUES (2)) AS t(hi)
SELECT (ARRAY[1, 2])[:hi] FROM (VALUES (2)) AS t(hi);

-- tokens of their own: ::, :=, strings, comments, quoted names

-- name: cast :many
-- expect: NN
-- rewrite: SELECT x::int FROM (VALUES ('1')) AS t(x)
SELECT x::int FROM (VALUES ('1')) AS t(x);

-- name: named_argument :many
-- expect: NN
-- rewrite: SELECT make_interval(days := 1)
SELECT make_interval(days := 1);

-- name: string_and_comment :many
-- expect: NN
-- rewrite: SELECT ':x' -- :y\n FROM (VALUES (1)) AS t(x)
SELECT ':x' -- :y
 FROM (VALUES (1)) AS t(x);

-- name: block_comment :many
-- expect: NN
-- rewrite: SELECT /* :x */ 1
SELECT /* :x */ 1;

-- name: nested_comment :many
-- expect: NN
-- note: PostgreSQL nests block comments: :y is still inside the outer one
-- rewrite: SELECT /* a /* :x */ :y */ 1
SELECT /* a /* :x */ :y */ 1;

-- a comment is a space: before a '[', after a value or ARRAY; glued to the colon

-- name: comment_before_subscript :many
-- expect: NN[NN]
-- rewrite: SELECT a /* c */ [:hi] FROM (VALUES (ARRAY[1, 2], 2)) AS t(a, hi)
SELECT a /* c */ [:hi] FROM (VALUES (ARRAY[1, 2], 2)) AS t(a, hi);

-- name: comment_before_array :many
-- expect: NN[⊤]
-- rewrite: SELECT ARRAY /* c */ [$1]
SELECT ARRAY /* c */ [:x];

-- name: comment_in_subscript :many
-- expect: ⊤
-- rewrite: SELECT a[/* c */$1] FROM (VALUES (ARRAY[1, 2])) AS t(a)
SELECT a[/* c */:i] FROM (VALUES (ARRAY[1, 2])) AS t(a);

-- name: comment_after_colon :many
-- rewrite: SELECT :/* c */x
-- refused: prepare
SELECT :/* c */x;

-- name: escape_string :many
-- expect: NN
-- rewrite: SELECT E'it\'s :x'
SELECT E'it\'s :x';

-- name: dollar_string :many
-- expect: NN
-- rewrite: SELECT $$ :x $$
SELECT $$ :x $$;

-- name: dollar_string_tag :many
-- expect: NN
-- rewrite: SELECT $tag$ :x $tag$
SELECT $tag$ :x $tag$;

-- name: quoted_name :many
-- expect: NN
-- rewrite: SELECT ":x" FROM (VALUES (1)) AS t(":x")
SELECT ":x" FROM (VALUES (1)) AS t(":x");

-- a statement read from a file after its metadata comment, blank lines and other comments:
-- its tokens don't start at offset 0, each $n must still land on its parameter, and the text
-- end at the last token (a trailing comment before the ';' included)

-- name: loaded_after_metadata :one
-- expect: NN
-- rewrite: SELECT * FROM (VALUES (1)) AS t(id) WHERE id = $1
SELECT * FROM (VALUES (1)) AS t(id) WHERE id = :id;


/* about loaded_after_comments */
-- name: loaded_after_comments :many
-- expect: NN ⊤
-- witness:
-- witness_params: 'a', NULL
-- note: x = :p1 holds: :p1 is 'a'
-- rewrite: SELECT $1, $2 FROM (VALUES ('a')) AS t(x) WHERE x = $1
SELECT :a, :b FROM (VALUES ('a')) AS t(x) WHERE x = :a;

-- name: loaded_trailing_comment :one
-- expect: NN[NN]
-- rewrite: SELECT x[:hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(x, y, hi) WHERE y = $1  -- trailing
  SELECT x[:hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(x, y, hi) WHERE y = :y  -- trailing
;

-- refused by the driver

-- name: positional :many
-- refused: rewrite
-- error: use :name parameters, not $1
SELECT $1;

-- name: reserved_conn :many
-- note: the generated function's own parameters
-- refused: rewrite
-- error: 'conn' can't be a parameter name
SELECT :conn;

-- name: reserved_timeout :many
-- refused: rewrite
-- error: 'timeout' can't be a parameter name
SELECT :timeout;

-- name: reserved_record_class :many
-- refused: rewrite
-- error: 'record_class' can't be a parameter name
SELECT :record_class;

-- name: reserved_column :many
-- refused: rewrite
-- error: 'column' can't be a parameter name
SELECT :column;

-- name: reserved_args :many
-- refused: rewrite
-- error: 'args' can't be a parameter name
SELECT :args;

-- name: python_keyword :many
-- refused: rewrite
-- error: 'class' can't be a parameter name
SELECT :class;

-- name: quoted_parameter_name :many
-- refused: rewrite
-- error: '"x"' can't be a parameter name
SELECT :"x";

-- name: dollar_in_name :many
-- refused: rewrite
-- error: 'a$b' can't be a parameter name
SELECT :a$b;

-- parameters written against the rules: the driver gives a statement PostgreSQL refuses, never
-- another query. Each FROM gives the columns the statement names, so that only the spelling
-- can be refused

-- name: glued_to_limit :many
-- refused: prepare
SELECT * FROM (VALUES (1)) AS t(id) LIMIT:n;

-- name: glued_to_like :many
-- refused: prepare
SELECT * FROM (VALUES ('a')) AS t(s) WHERE s LIKE:p;

-- name: glued_to_between :many
-- refused: prepare
SELECT * FROM (VALUES (1)) AS t(x) WHERE x BETWEEN:lo AND :hi;

-- name: glued_to_first :many
-- refused: prepare
SELECT * FROM (VALUES (1)) AS t(x) FETCH FIRST:n ROWS ONLY;

-- name: space_after_colon :many
-- refused: prepare
SELECT * FROM (VALUES (1)) AS t(id) WHERE id = : id;

-- name: slice_glued_to_bound :many
-- refused: prepare
SELECT a[lo :hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi);

-- name: subscript_parameter :many
-- refused: prepare
SELECT a[:lo:hi] FROM (VALUES (ARRAY[1, 2], 1, 2)) AS t(a, lo, hi);

-- name: json_value_glued :many
-- refused: prepare
SELECT json_object('k' :v) FROM (VALUES (1)) AS t(v);

-- name: hex_string_after_colon :many
-- note: x'1F' is one literal: no name follows the colon
-- refused: prepare
SELECT :x'1F';

-- name: national_string_after_colon :many
-- note: n'a' is the keyword NCHAR, then a string
-- refused: prepare
SELECT :n'a';
