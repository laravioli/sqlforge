-- name resolution: the shapes of a qualifier's closed issues about PostgreSQL's
-- name resolution, on schema zz_sqlglot: x(a, b), y(b, c), z(b, c), w(d, e),
-- nn(a, b) NOT NULL, zz(a), "Cards"("Name", name)
-- search_path: zz_sqlglot

-- name: is_9407_comma_then_using_star :many
-- expect: ⊤ ⊤ NN ⊤ ⊤
-- note: JOIN binds tighter than the comma: USING compares y.b and z.b; x keeps its own b, first
SELECT * FROM x, y JOIN z USING (b);

-- name: is_9407_comma_then_using_columns :many
-- expect: ⊤ ⊤ ⊤
SELECT x.b, y.c, z.c FROM x, y JOIN z USING (b);

-- name: is_9426_natural_then_on_star :many
-- expect: NN ⊤ ⊤ NN ⊤
-- witness: INSERT INTO x VALUES (NULL, 1); INSERT INTO y VALUES (1, NULL); INSERT INTO z VALUES (1, 1)
-- note: z joins with ON and keeps its own b: five columns
SELECT * FROM x NATURAL JOIN y JOIN z ON x.b = z.b;

-- name: is_9426_using_then_using_star :many
-- expect: NN NN ⊤ ⊤
-- note: the second USING merges c; z's b stays
SELECT * FROM x JOIN y USING (b) JOIN z USING (c);

-- name: is_8986_full_then_using :many
-- expect: NN ⊤ ⊤ ⊤
SELECT b, x.a, y.c, z.c FROM x FULL JOIN y USING (b) JOIN z USING (b);

-- name: is_8986_right_then_using :many
-- expect: NN ⊤ ⊤ ⊤
-- note: after a RIGHT join the merged b is y's
SELECT b, x.a, y.c, z.c FROM x RIGHT JOIN y USING (b) JOIN z USING (b);

-- name: is_8890_side_star_over_using :many
-- expect: NN ⊤
SELECT y.* FROM x JOIN y USING (b);

-- name: is_8890_both_sides_star_over_full_using :many
-- expect: ⊤ ⊤ ⊤ ⊤
-- note: each side's own b, NULL-extended on its side: never COALESCE
SELECT x.*, y.* FROM x FULL JOIN y USING (b);

-- name: is_8505_aliased_parenthesized_join :many
-- expect: ⊤ ⊤ ⊤ ⊤ ⊤ ⊤
SELECT * FROM ((x JOIN y ON TRUE) CROSS JOIN w) AS j;

-- name: is_7879_natural_common_column :many
-- expect: NN
SELECT b FROM x NATURAL JOIN y;

-- name: is_7879_natural_full_star :many
-- expect: ⊤ ⊤ ⊤
-- note: the merged b is COALESCE(x.b, y.b)
SELECT * FROM x NATURAL FULL JOIN y;

-- name: is_7279_schema_qualified_beside_alias :many
-- expect: ⊤ NN
-- note: zz_sqlglot.x.b is the x written without alias, not x2
SELECT zz_sqlglot.x.a, x2.a FROM x JOIN y ON zz_sqlglot.x.b = y.b JOIN x AS x2 ON x2.a = y.c;

-- name: is_7308_cte_alias_collision_correlated :many
-- expect: NN NN
-- note: the CTE's one row has id 1: x2 finds it, max is 1
WITH x AS (SELECT 1 AS id) SELECT x.id, (SELECT max(x2.id) FROM x AS x2 WHERE x2.id = x.id) AS mx FROM x;

-- name: is_6639_unknown_inner_name_is_outer :many
-- expect: ⊤
-- note: y has no a: a is x.a, a correlated subquery
SELECT b FROM x WHERE a = (SELECT a FROM y ORDER BY c DESC NULLS LAST LIMIT 1);

-- name: is_5807_outer_alias_in_exists :many
-- expect: NN ⊤
SELECT * FROM x AS s WHERE EXISTS (SELECT 1 FROM y WHERE c > s.a);

-- name: is_5698_name_of_its_own_projection :many
-- expect: NN
SELECT coalesce(count(DISTINCT c)) AS c FROM y;

-- name: is_4245_alias_reused_in_nested_subqueries :many
-- expect: ⊤
SELECT o.a FROM (SELECT o.a FROM (SELECT o.a FROM x AS o) AS o) AS o;

-- name: is_4245_alias_reused_correlated :many
-- expect: ⊤
-- note: the inner t is y, the outer t is x: the WHERE's t.b reads x
SELECT t.a FROM x AS t WHERE t.b IN (SELECT t.b FROM y AS t WHERE t.c > 0);

-- name: is_4112_on_then_using :many
-- expect: ⊤
SELECT x.a FROM x JOIN y ON x.b = y.b JOIN z USING (c);

-- name: is_6132_on_sees_its_join_only :many
-- expect: ⊤
SELECT x.a FROM x JOIN y ON x.b = c JOIN z ON z.c = y.c;

-- name: is_1898_nested_join_without_parentheses :many
-- expect: ⊤ ⊤ ⊤ ⊤ ⊤ ⊤
-- note: x LEFT JOIN (y JOIN z ON y.c = z.c) ON x.b = y.b
SELECT * FROM x LEFT JOIN y JOIN z ON y.c = z.c ON x.b = y.b;

-- name: is_9000_parenthesized_joins_both_sides :many
-- expect: NN ⊤ ⊤ ⊤
-- witness: INSERT INTO x VALUES (1, 1); INSERT INTO z VALUES (1, 1); INSERT INTO w VALUES ('1', NULL)
SELECT x.a, y.c, z.c AS zc, w.d FROM (x LEFT JOIN y ON x.b = y.b) INNER JOIN (z LEFT JOIN w ON z.c::text = w.d) ON x.a = z.b;

-- name: is_2683_self_join_star :many
-- expect: ⊤ NN ⊤ NN
SELECT * FROM x AS a INNER JOIN x AS b ON (a.b = b.b);

-- name: is_1538_cte_read_under_alias :many
-- expect: ⊤ ⊤
WITH y2 AS (SELECT b, c FROM y) SELECT a, y3.c FROM x JOIN y2 AS y3 ON x.b = y3.b;

-- name: is_1801_whole_row_of_left_joined_table :many
-- expect: ⊤ ⊤@zz_sqlglot.y
-- note: y, the whole row of a NULL-extended table, is NULL
SELECT x.a, y FROM x LEFT JOIN y ON x.b = y.b;

-- name: is_1801_whole_row_star_of_table :many
-- expect: NN@zz_sqlglot.x
SELECT x FROM x;

-- name: is_222_chain_of_using :many
-- expect: NN ⊤ ⊤ ⊤ NN
-- witness: INSERT INTO y VALUES (1, NULL); INSERT INTO z VALUES (1, NULL); INSERT INTO x VALUES (NULL, 1); INSERT INTO nn VALUES (1, 1)
SELECT * FROM y JOIN z USING (b) JOIN x USING (b) JOIN nn USING (b);

-- name: is_4572_cte_name_case_folded :many
-- expect: ⊤
WITH Cte AS (SELECT a FROM x) SELECT a FROM CTE;

-- name: is_6167_quoted_cte_name :many
-- expect: ⊤
WITH "Cte" AS (SELECT a FROM x) SELECT "Cte".a FROM "Cte";

-- name: is_5319_cte_shadows_table :many
-- expect: NN
-- note: x is the CTE: its one column q, never the table's a, b
WITH x AS (SELECT 1 AS q) SELECT * FROM x;

-- name: is_6071_mixed_case_columns :many
-- expect: ⊤ NN
-- note: "Name" and name are two columns ("Name" nullable, name NOT NULL)
SELECT "Name", name FROM "Cards";

-- name: is_6071_mixed_case_qualified :many
-- expect: ⊤ NN
SELECT c."Name", "Cards".name FROM "Cards" JOIN "Cards" AS c ON c.name = "Cards".name;

-- name: is_2860_set_operation_in_subquery :many
-- expect: NN
SELECT a FROM x WHERE a IN (SELECT a FROM x INTERSECT SELECT b FROM y);
