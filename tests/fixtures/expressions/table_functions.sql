-- XMLTABLE and JSON_TABLE in FROM: a row for each item the row path finds, none on a NULL
-- document (tfuncFetchRows); XMLTABLE's ordinality is never NULL, a NOT NULL column raises
-- rather than give a NULL, a DEFAULT fills a column whose path finds nothing (tfuncLoadRows)

-- name: xmltable_columns :many
-- expect: ⊤ NN NN
-- note: the second item has no a; neither has a b: its DEFAULT
SELECT xt.a, xt.b, xt.o
FROM XMLTABLE('/r/i' PASSING CAST('<r><i><a>1</a></i><i/></r>' AS xml)
              COLUMNS a int PATH 'a', b text PATH 'b' DEFAULT 'none', o FOR ORDINALITY) AS xt;

-- name: xmltable_not_null :many
-- expect: NN
SELECT xt.a
FROM XMLTABLE('/r/i' PASSING CAST('<r><i><a>1</a></i><i><a>2</a></i></r>' AS xml)
              COLUMNS a int PATH 'a' NOT NULL) AS xt;

-- name: xmltable_null_document :many
-- expect: ⊥
SELECT xt.a FROM XMLTABLE('/r' PASSING CAST(NULL AS xml) COLUMNS a int PATH 'a') AS xt;

-- name: json_table_columns :many
-- expect: ⊤ NN
-- note: the second element has no a
SELECT jt.a, jt.o
FROM JSON_TABLE(CAST('[{"a": 1}, {}]' AS jsonb), '$[*]'
                COLUMNS (a int PATH '$.a', o FOR ORDINALITY)) AS jt;

-- name: json_table_null_document :many
-- expect: ⊥
SELECT jt.a FROM JSON_TABLE(CAST(NULL AS jsonb), '$' COLUMNS (a int PATH '$.a')) AS jt;
