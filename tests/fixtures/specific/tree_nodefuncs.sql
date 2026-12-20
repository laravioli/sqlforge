-- the statements test_tree_nodefuncs.py reads (expr_type: each node's type), on schema
-- tree_nodefuncs (db/tree_nodefuncs.sql). Each result column is named after the node at its
-- top (its class in lower case, a suffix after _ telling the variants apart), and PostgreSQL
-- gives its type; the nodes never at a column's top are the test's own table

-- name: var :one
-- expect: NN NN
SELECT v.a AS var, v AS var_row FROM (VALUES (1::int8)) AS v (a);

-- name: const_param :one
-- expect: NN NN NUL ⊤ ⊤
-- params: 1, 'a'
-- witness:
-- witness_params: NULL, NULL
-- note: :p2 alone is a text parameter, PostgreSQL's choice for an untyped one
SELECT 1 AS const, 'a' AS const_text, NULL::date AS const_null, :p1::int8 AS param,
       :p2 AS param_text;

-- name: aggregates :one
-- expect: NN NN NN NN
SELECT count(*) AS aggref, sum(v.a) AS aggref_sum, GROUPING(v.a) AS groupingfunc,
       row_number() OVER () AS windowfunc
FROM (VALUES (1::int8)) AS v (a) GROUP BY v.a;

-- name: subscripts :one
-- expect: NN NN NN
SELECT (ARRAY[1, 2])[1] AS subscriptingref, (ARRAY[1, 2])[1:1] AS subscriptingref_slice,
       ('{"k": 1}'::jsonb)['k'] AS subscriptingref_jsonb;

-- name: calls :one
-- expect: NN NN NN NN NN NN
-- note: secs => 1 is a NamedArgExpr, its argument cast to secs' type
SELECT lower('A') AS funcexpr, 1::int8 AS funcexpr_cast, make_interval(secs => 1) AS funcexpr_named,
       CURRENT_DATE AS sqlvaluefunction, CURRENT_TIMESTAMP(3) AS sqlvaluefunction_precision,
       CURRENT_USER AS sqlvaluefunction_user;

-- name: operators :one
-- expect: NN NN NN NN NUL NN NN
-- note: NULLIF is of its first argument's type
SELECT 1 + 2 AS opexpr, 1 = 2 AS opexpr_bool, 1 IS DISTINCT FROM 2 AS distinctexpr,
       NULLIF(1::int8, 2) AS nullifexpr, NULLIF(1, 1) AS nullifexpr_null,
       1 = ANY (ARRAY[1]) AS scalararrayopexpr, 1 IN (1, 2) AS scalararrayopexpr_in;

-- name: predicates :one
-- expect: NN NN NN NN NN NN
SELECT true AND false AS boolexpr, NOT true AS boolexpr_not, (1, 2) < (3, 4) AS rowcompareexpr,
       1 IS NULL AS nulltest, true IS TRUE AS booleantest, '{}' IS JSON AS jsonispredicate;

-- name: sublinks :one
-- expect: NN NN NN NN NN NN NN
-- note: ARRAY(SELECT ARRAY[1]) is int[] too: an array of arrays is a two-dimensional array
SELECT EXISTS (SELECT 1) AS sublink_exists, (SELECT 1::int8) AS sublink_expr,
       1 = ANY (SELECT 1) AS sublink_any, 1 = ALL (SELECT 1) AS sublink_all,
       (1, 2) = (SELECT 1, 2) AS sublink_rowcompare, ARRAY(SELECT 1) AS sublink_array,
       ARRAY(SELECT ARRAY[1]) AS sublink_array_of_arrays;

-- name: rows :one
-- expect: NN NN NN NN
-- note: a child's row cast to its parent's row type is a ConvertRowtypeExpr
SELECT (ROW(1, 'a')::tree_nodefuncs.pair).a AS fieldselect, ROW(1, 'a') AS rowexpr,
       ROW(1, 'a')::tree_nodefuncs.pair AS rowexpr_typed,
       ROW(1, 'a', 2)::tree_nodefuncs.child::tree_nodefuncs.parent AS convertrowtypeexpr;

-- name: casts :one
-- expect: NN NN NN NN NN
-- note: v.arr::int8[] is an ArrayCoerceExpr, its elements cast through a CaseTestExpr;
-- ARRAY[1, 2]::int8[] would be an ArrayExpr of int8 elements
SELECT v.s::text AS relabeltype, 1::text AS coerceviaio, v.arr::int8[] AS arraycoerceexpr,
       'a' COLLATE "C" AS collateexpr, 1::tree_nodefuncs.positive AS coercetodomain
FROM (VALUES ('a'::varchar, ARRAY[1, 2])) AS v (s, arr);

-- name: conditionals :one
-- expect: NN NN NN NN NN NN
-- note: CASE 1::int8 WHEN 1 compares a CaseTestExpr, of the operand's type, to 1
SELECT CASE WHEN true THEN 1 END AS caseexpr, CASE 1::int8 WHEN 1 THEN 'a' END AS caseexpr_operand,
       COALESCE(NULL, 1::int8) AS coalesceexpr, GREATEST(1, 2.5) AS minmaxexpr,
       ARRAY[1, 2] AS arrayexpr, ARRAY[[1], [2]] AS arrayexpr_nested;

-- name: xml :one
-- expect: NN NN NN
SELECT xmlelement(name a) AS xmlexpr, xmlserialize(content '<a/>'::xml AS text) AS xmlexpr_serialize,
       '<a/>'::xml IS DOCUMENT AS xmlexpr_document;

-- name: json :one
-- expect: NN NN NN NN NUL NN
-- note: '[1]' FORMAT JSON is a JsonValueExpr, the text formatted as json; JSON_QUERY finds
-- no item at $.a: NULL ON EMPTY
SELECT JSON_OBJECT('a': 1) AS jsonconstructorexpr,
       JSON_ARRAY(1 RETURNING jsonb) AS jsonconstructorexpr_jsonb,
       JSON_ARRAY('[1]' FORMAT JSON) AS jsonconstructorexpr_formatted,
       JSON_VALUE('{"a": 1}'::jsonb, '$.a' RETURNING int) AS jsonexpr_value,
       JSON_QUERY('{}'::jsonb, '$.a') AS jsonexpr_query,
       JSON_EXISTS('{}'::jsonb, '$.a') AS jsonexpr_exists;

-- name: json_behavior_default :one
-- expect: NN
-- note: each DEFAULT is cast to RETURNING's type when PostgreSQL analyses it
SELECT JSON_VALUE('{}'::jsonb, '$.a' RETURNING int8 DEFAULT 5 ON EMPTY DEFAULT 6 ON ERROR)
       AS jsonexpr;

-- name: json_behavior_null :one
-- expect: NUL
-- note: each NULL is an int4 NULL constant, cast to text at run time
SELECT JSON_VALUE('{}'::jsonb, '$.a' RETURNING text NULL ON EMPTY NULL ON ERROR) AS jsonexpr;

-- name: json_behavior_error :one
-- expect: NN
-- note: ERROR holds no expression
SELECT JSON_VALUE('{"a": 1}'::jsonb, '$.a' ERROR ON EMPTY ERROR ON ERROR) AS jsonexpr;

-- name: insert_identity :one
-- engine: bypass
-- note: the rewriter fills in the identity column id with a NextValueExpr
INSERT INTO tree_nodefuncs.item (label) VALUES ('a') RETURNING id AS var;

-- name: insert_on_conflict :one
-- engine: bypass
-- note: ON CONFLICT (id) names its column in an InferenceElem
INSERT INTO tree_nodefuncs.item (id, label) OVERRIDING SYSTEM VALUE VALUES (1, 'a')
ON CONFLICT (id) DO NOTHING RETURNING label AS var;

-- name: update_field :many
-- engine: bypass
-- note: SET p.a = 1 assigns p a FieldStore
UPDATE tree_nodefuncs.item SET p.a = 1 RETURNING p AS var;

-- name: update_multiexpr :many
-- engine: bypass
-- note: SET (label, n) = (SELECT ...) is a MULTIEXPR SubLink, in a junk entry
UPDATE tree_nodefuncs.item SET (label, n) = (SELECT 'a', 1) RETURNING n AS var;

-- name: delete_current_of :exec
-- note: the cursor is found when the statement runs: preparing it needs none
DELETE FROM tree_nodefuncs.item WHERE CURRENT OF c;

-- name: update_view_returning :many
-- engine: bypass
-- requires: pg18
-- note: next_id is id + 1 in the view: old.next_id and new.next_id come wrapped in a
-- ReturningExpr
UPDATE tree_nodefuncs.next_ids SET label = 'b'
RETURNING old.next_id AS returningexpr, new.next_id AS returningexpr_new;

-- name: merge_returning :many
-- engine: bypass
-- requires: pg17
MERGE INTO tree_nodefuncs.item i USING (VALUES (1)) AS s (id) ON i.id = s.id
WHEN MATCHED THEN DELETE RETURNING merge_action() AS mergesupportfunc;
