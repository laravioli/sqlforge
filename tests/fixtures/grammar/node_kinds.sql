-- one statement per node kind a query's tree can hold, on schema parser_tables
-- (db/parser_tables.sql)
-- search_path: parser_tables

-- name: aggregates :many
SELECT count(*), sum(n) FILTER (WHERE n > 0), array_agg(n ORDER BY n DESC), count(DISTINCT s) FROM t;

-- name: arrays_and_subscripts :many
SELECT arr::bigint[], ARRAY[n, 1], arr[1], arr[1:2], j['a'] FROM t;

-- name: boolean_tests :many
SELECT (n > 0) IS TRUE, n IS NULL, n IS DISTINCT FROM 1, NULLIF(n, 0) FROM t WHERE n > 0 AND s <> '' OR NOT n < 0;

-- name: case_coalesce_greatest :many
SELECT CASE n WHEN 1 THEN 'a' ELSE 'b' END, CASE WHEN n > 0 THEN 1 END, COALESCE(n, 0), GREATEST(n, 1) FROM t;

-- name: casts_and_collate :many
SELECT 5::posint, t.s::int, t.s::varchar, t.s COLLATE "C", c::t FROM t, child c;

-- name: rows_any_in :many
SELECT (p).a, ROW(n, s), (n, id) < (1, 2), n = ANY(arr), n IN (1, 2) FROM t;

-- name: calls_and_sql_functions :many
SELECT lower(s), make_interval(days => 1), current_date, current_user, localtimestamp(2) FROM t;

-- name: sublinks :many
SELECT EXISTS (SELECT 1 FROM t), n IN (SELECT n FROM t), ARRAY(SELECT n FROM t), (SELECT max(n) FROM t) FROM t;

-- name: grouping_sets :many
SELECT GROUPING(n), n, s, count(*) FROM t GROUP BY ROLLUP (n), CUBE (s), GROUPING SETS ((n, s));

-- name: windows :many
SELECT row_number() OVER w, sum(n) FILTER (WHERE n > 0) OVER (PARTITION BY s ORDER BY n ROWS BETWEEN 1 PRECEDING AND CURRENT ROW) FROM t WINDOW w AS (ORDER BY n);

-- name: from_items :many
SELECT * FROM t JOIN t t2 USING (id) LEFT JOIN LATERAL (SELECT t.n) l ON true, generate_series(1, 2) WITH ORDINALITY g, ROWS FROM (generate_series(1, 2), generate_series(1, 3)) r, (VALUES (1, 'a')) v(a, b);

-- name: tablesample :many
SELECT * FROM t TABLESAMPLE SYSTEM (10) REPEATABLE (1);

-- name: xml :many
SELECT XMLELEMENT(NAME e, XMLATTRIBUTES(n AS a), n), XMLCONCAT(x, x), XMLFOREST(n), XMLPI(NAME p), XMLROOT(x, VERSION '1.0'), XMLSERIALIZE(CONTENT x AS text), x IS DOCUMENT, XMLPARSE(CONTENT s) FROM t;

-- name: xmltable :many
SELECT * FROM t, XMLTABLE('/r' PASSING x COLUMNS a int PATH 'a', o FOR ORDINALITY) xt;

-- name: json_constructors :many
SELECT JSON_OBJECT('a': n RETURNING jsonb), JSON_ARRAY(n), s IS JSON, JSON_OBJECTAGG(s: n), JSON_ARRAYAGG(n ORDER BY n), JSON_OBJECT('b': s FORMAT JSON) FROM t GROUP BY s, n;

-- name: json_query_functions :many
-- requires: pg17
SELECT JSON_VALUE(j, '$.a' RETURNING int DEFAULT 0 ON EMPTY ERROR ON ERROR), JSON_QUERY(j, '$.b' WITH WRAPPER), JSON_EXISTS(j, '$.c'), JSON(s), JSON_SCALAR(n), JSON_SERIALIZE(j) FROM t;

-- name: json_table :many
-- requires: pg17
SELECT * FROM t, JSON_TABLE(j, '$' COLUMNS (a int PATH '$.a', NESTED PATH '$.b[*]' COLUMNS (c int PATH '$'), NESTED PATH '$.d[*]' COLUMNS (e int PATH '$'))) jt;

-- name: recursive_with :many
WITH RECURSIVE r(k) AS (SELECT 1 UNION ALL SELECT k + 1 FROM r WHERE k < 3) SEARCH DEPTH FIRST BY k SET ord CYCLE k SET cyc USING pth SELECT * FROM r;

-- name: materialized_with :many
WITH m AS MATERIALIZED (SELECT n FROM t) SELECT * FROM m;

-- name: set_operations :many
SELECT n FROM t UNION SELECT 1 INTERSECT SELECT 2 EXCEPT ALL SELECT 3 ORDER BY 1 LIMIT 2 OFFSET 1;

-- name: locking :many
SELECT * FROM t FOR UPDATE SKIP LOCKED;

-- name: distinct_on_with_ties :many
SELECT DISTINCT ON (n) n, s FROM t ORDER BY n, s FETCH FIRST 2 ROWS WITH TIES;

-- name: insert_on_conflict :many
INSERT INTO t (id, n, s) VALUES (1, DEFAULT, 'a') ON CONFLICT (id) WHERE n > 0 DO UPDATE SET n = EXCLUDED.n WHERE t.n < 5 RETURNING *;

-- name: insert_overriding :exec
INSERT INTO t (id, p) OVERRIDING SYSTEM VALUE SELECT id, p FROM t;

-- name: update_multiple_columns :many
UPDATE t SET p.a = 1, n = DEFAULT, (s, d) = (SELECT 'x', 1) FROM t t2 WHERE t.id = t2.id RETURNING t.n;

-- name: update_returning_old_new :many
-- requires: pg18
UPDATE t SET n = 1 RETURNING old.n, new.n, old.*;

-- name: delete_using :many
DELETE FROM t USING t t2 WHERE t.id = t2.id RETURNING t.*;

-- name: merge :exec
MERGE INTO t USING (SELECT 1 AS id) s ON t.id = s.id WHEN MATCHED AND t.n > 0 THEN UPDATE SET n = 1 WHEN MATCHED THEN DELETE WHEN NOT MATCHED THEN INSERT (id) VALUES (s.id);

-- name: merge_returning :many
-- requires: pg17
MERGE INTO t USING (SELECT 1 AS id) s ON t.id = s.id WHEN NOT MATCHED BY SOURCE THEN DELETE WHEN NOT MATCHED THEN DO NOTHING RETURNING merge_action(), t.*;

-- name: parameters :many
SELECT :p1::int + n, :p2::text FROM t;

-- name: delete_current_of :exec
DELETE FROM t WHERE CURRENT OF c;
