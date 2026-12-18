-- name resolution: one query per rule of PostgreSQL's, each with what PostgreSQL reads (its
-- note), on schema zz_names (db/inference_names.sql): a(id, k, x, v), b(id, k, y, v), c(id, k, x, y),
-- t(t, id, k), x(id, a, k), "M"("X", x, id). test_inference_names.py checks the claims on
-- data where a column read from the wrong table, column or level shows.
-- search_path: zz_names

-- name: column_at_outer_level_before_row :many
-- expect: ⊤
-- note: t is no column of a: the outer level's column t.t, a column at any level coming before a whole row
SELECT (SELECT t FROM a LIMIT 1) AS r FROM t;

-- name: row_when_no_column :many
-- expect: ⊤
-- note: no level has a column named a: the outer FROM item a's whole row, then its column x
SELECT (SELECT (a).x FROM b LIMIT 1) AS r FROM a;

-- name: table_named_like_its_column :many
-- expect: ⊤
-- note: the column t.t, not the row
SELECT t FROM t;

-- name: table_without_its_name_as_column :many
-- expect: NN@zz_names.x
-- note: x has no column x: the item's whole row
SELECT x FROM x;

-- name: column_named_like_a_table :many
-- expect: ⊤
-- note: x's column a (the table a is not in FROM)
SELECT a FROM x;

-- name: alias_named_like_a_column :many
-- expect: ⊤
-- note: the column k of the item k, not its whole row
SELECT k FROM a AS k;

-- name: alias_named_like_a_column_qualified :many
-- expect: ⊤ ⊤
-- note: k.k is a.k
SELECT k.k, k.x FROM a AS k;

-- name: inner_alias_hides_outer_one :many
-- expect: ⊤ ⊤
-- note: inside, a is c: a.x is c.x; outside, a.x is a.x
SELECT a.x, (SELECT max(a.x) FROM c AS a) AS inner_x FROM a;

-- name: inner_alias_hides_outer_table :many
-- expect: ⊤
-- note: inside, b is c (its alias), so b.y is c.y; a.k is the outer a
SELECT (SELECT max(b.y) FROM c AS b WHERE b.k = a.k) AS r FROM a JOIN b ON a.k = b.k;

-- name: lateral_sees_its_left :many
-- expect: ⊤
-- note: x is a.x, on the left
SELECT s.n FROM a, LATERAL (SELECT x + 1 AS n) AS s;

-- name: lateral_inner_column_first :many
-- expect: ⊤
-- note: x is c.x: the subquery's own FROM comes before the items on its left
SELECT s.n FROM a, LATERAL (SELECT x AS n FROM c) AS s;

-- name: not_lateral_skips_its_left :many
-- expect: ⊤
-- note: s is not LATERAL: it skips b and reads the outer a
SELECT (SELECT max(s.n) FROM b, (SELECT a.k AS n) AS s) AS r FROM a;

-- name: using_merged_from_a_subquery :many
-- expect: ⊤
-- note: k is the merged column, COALESCE(a.k, b.k)
SELECT (SELECT k) AS r FROM a FULL JOIN b USING (k);

-- name: using_inner_level_first :many
-- expect: ⊤
-- note: inside, k is c.k (the innermost level first), not the merged k
SELECT (SELECT max(c.x) FROM c WHERE c.k = k) AS r FROM a JOIN b USING (k);

-- name: using_after_a_comma :many
-- expect: NN ⊤ ⊤ ⊤ NN NN ⊤ ⊤ NN ⊤ ⊤
-- witness: INSERT INTO a (id) VALUES (1); INSERT INTO b (id, k) VALUES (1, 1); INSERT INTO c (id, k, x) VALUES (1, 1, NULL)
-- note: USING joins b and c only (JOIN binds tighter than the comma): a's columns, then k, b's, c's
SELECT * FROM a, b JOIN c USING (k);

-- name: using_sides_qualified :many
-- expect: ⊤ ⊤ ⊤
-- note: RIGHT JOIN: the merged k is b.k; a.k and b.k stay the sides' own
SELECT k, a.k AS ak, b.k AS bk FROM a RIGHT JOIN b USING (k);

-- name: using_full_chain :many
-- expect: ⊤
-- note: the second USING reads the first merged k: COALESCE(COALESCE(a.k, b.k), c.k)
SELECT k FROM a FULL JOIN b USING (k) FULL JOIN c USING (k);

-- name: using_two_columns_star :many
-- expect: NN NN ⊤ ⊤ ⊤ ⊤
-- witness: INSERT INTO a (id, k, x, v) VALUES (1, NULL, 1, NULL); INSERT INTO c (id, k, x, y) VALUES (1, NULL, 1, 1)
-- note: id, x merged first, then a's k, v and c's k, y
SELECT * FROM a JOIN c USING (id, x);

-- name: natural_without_common_columns :many
-- expect: NN ⊤ ⊤ ⊤ ⊤ NN ⊤
-- note: no common name after the column lists: a cross join
SELECT * FROM a AS p(i1, k1, x1, v1) NATURAL JOIN t AS q(t1, i2, k2);

-- name: natural_after_a_column_list :many
-- expect: NN NN ⊤ ⊤ ⊤ ⊤
-- witness: INSERT INTO a (id, k, x, v) VALUES (1, NULL, 1, 'v'); INSERT INTO b (id, k, y, v) VALUES (1, 1, NULL, 'v')
-- note: k renamed kk: the common names are id and v
SELECT * FROM a AS p(id, kk) NATURAL JOIN b;

-- name: natural_left :many
-- expect: NN ⊤ ⊤ ⊤
-- note: common names id and k, the left side's order
SELECT * FROM t NATURAL LEFT JOIN x;

-- name: with_hides_a_table :many
-- expect: ⊤ ⊤
-- note: a is the WITH query, not the table
WITH a AS (SELECT id, k + 100 AS x FROM b) SELECT a.x, x FROM a;

-- name: with_body_reads_the_outer_one :many
-- expect: ⊤
-- note: the inner c's body reads the outer c (a WITH query isn't visible in its own body)
WITH c AS (SELECT id, x FROM a) SELECT (WITH c AS (SELECT id, x + 1 AS x FROM c) SELECT max(x) FROM c) AS r FROM c;

-- name: with_sees_the_earlier_ones :many
-- expect: NN
-- note: s reads w, defined before it
WITH w AS (SELECT id FROM a), s AS (SELECT id FROM w) SELECT * FROM s;

-- name: with_reads_an_outer_column :many
-- expect: ⊤
-- note: a correlated WITH query: a.x is the outer row's (the engine refuses it, the resolver binds it)
SELECT (WITH w AS (SELECT a.x AS n) SELECT n FROM w) AS r FROM a;

-- name: with_column_list_then_alias_list :many
-- expect: NN ⊤
-- note: columns r, q: the alias list renames over the WITH column list
WITH w(p, q) AS (SELECT id, k FROM a) SELECT * FROM w AS z(r);

-- name: with_inside_a_subquery_hides_a_table :many
-- expect: ⊤
-- note: b is the WITH query inside the subquery
SELECT s.n FROM (WITH b AS (SELECT x AS n FROM a) SELECT n FROM b) AS s;

-- name: alias_list_renames_the_first_columns :many
-- expect: NN ⊤
-- note: y is a.id, x is a.x
SELECT y, x FROM a AS q(y);

-- name: field_of_a_renamed_row :many
-- expect: NN ⊤
-- note: (q).y is a.id, through q's names
SELECT (q).y, (q).x FROM a AS q(y);

-- name: field_of_a_renamed_subquery_row :many
-- expect: NN
-- note: z is the subquery's w
SELECT (s).z FROM (SELECT 1 AS w, x FROM a) AS s(z);

-- name: set_operation_named_by_its_left :many
-- expect: ⊤
-- note: one column, n
SELECT x AS n FROM a UNION SELECT y FROM b;

-- name: set_operation_in_a_with_column_list :many
-- expect: ⊤
-- note: p renames the set operation's column
WITH w(p) AS (SELECT x FROM a UNION ALL SELECT y FROM b) SELECT p FROM w;

-- name: schema_table_column :many
-- expect: ⊤
-- note: schema.table.column of a table written without alias
SELECT zz_names.a.x FROM a;

-- name: two_subqueries_without_alias :many
-- expect: ⊤ ⊤
-- note: PostgreSQL 16+: read unqualified
SELECT p, q FROM (SELECT x AS p FROM a), (SELECT y AS q FROM b);

-- name: one_table_twice :many
-- expect: ⊤ ⊤ NN
-- note: two items, one table
SELECT a1.x AS x1, a2.x AS x2, id FROM a AS a1 JOIN a AS a2 USING (id);

-- name: in_reads_its_test_outside :many
-- expect: NN
-- note: the test x is a.x, the subquery's x is c.x
SELECT id FROM a WHERE x IN (SELECT x FROM c);

-- name: exists_reuses_an_alias :many
-- expect: NN
-- note: inside, a is b and k is b.k; outside, id is a.id
SELECT id FROM a WHERE EXISTS (SELECT 1 FROM b AS a WHERE a.k = k);

-- name: lateral_left_join :many
-- expect: NN ⊤
-- note: LEFT JOIN LATERAL reads the left a
SELECT a.id, s.n FROM a LEFT JOIN LATERAL (SELECT max(b.y) + a.x AS n FROM b WHERE b.k = a.k) AS s ON true;

-- name: whole_row_in_a_call :many
-- expect: NN
-- note: a is the item's whole row
SELECT row_to_json(a) AS j FROM a;

-- name: star_of_a_row_in_a_call :many
-- expect: NN
-- note: a.* outside a select list: the row
SELECT row_to_json(a.*) AS j FROM a;

-- name: scalar_subqueries_named :many
-- expect: ⊤ NN
-- note: columns max and count
SELECT (SELECT max(y) FROM b), (SELECT count(*) FROM c);

-- name: three_levels :many
-- expect: ⊤
-- witness: INSERT INTO a (id) VALUES (1); INSERT INTO b (id, k) VALUES (1, 1); INSERT INTO t (t, id, k) VALUES (5, 1, 1)
-- note: b one level up, a two
SELECT (SELECT (SELECT max(t.t) FROM t WHERE t.k = b.k AND t.id = a.id) FROM b WHERE b.id = a.id) AS r FROM a;

-- name: column_named_like_a_with_query :many
-- expect: ⊤
-- note: k is the column a.k, not the WITH query's row
WITH k AS (SELECT 1 AS n) SELECT k FROM a, k;

-- name: row_of_a_with_query :many
-- expect: NN
-- note: w has no column w: its whole row
WITH w AS (SELECT 1 AS n, 2 AS m) SELECT w FROM w;

-- name: using_after_a_comma_sides :many
-- expect: ⊤ NN NN
-- note: USING after a comma: b and c are joined, a is beside them
SELECT a.k AS ak, b.k AS bk, c.k AS ck FROM a, b JOIN c USING (k);

-- name: parenthesized_natural_join :many
-- expect: ⊤ ⊤
-- note: inside the parentheses id, k and y are merged: y is the merged column (a has none)
SELECT a.x, y FROM a LEFT JOIN (b NATURAL JOIN c) ON y > a.x;

-- name: subquery_without_alias_in_a_join :many
-- expect: ⊤
-- note: a joined subquery without alias, its columns read unqualified
SELECT p FROM a JOIN (SELECT y AS p, k AS kk FROM b) ON a.k = kk;

-- name: natural_full_join_star :many
-- expect: NN ⊤ ⊤ ⊤ ⊤
-- note: merged id and k (COALESCE), then b's y, v, then c's a
SELECT * FROM b NATURAL FULL JOIN x AS c;

-- name: natural_left_then_using_star :many
-- expect: NN NN NN ⊤ ⊤ NN ⊤
-- witness: INSERT INTO t (t, id, k) VALUES (NULL, 1, 1), (5, 2, 1); INSERT INTO a (id, k, x, v) VALUES (1, 1, NULL, 'v'), (2, 1, 3, 'v'); INSERT INTO b (id, k, y, v) VALUES (3, 1, NULL, 'v'), (4, 1, 2, 'v')
-- note: the NATURAL join's merged k and a's v are joined with b's
SELECT * FROM t NATURAL LEFT JOIN a JOIN b USING (k, v);

-- name: with_reads_two_levels_up :many
-- expect: ⊤
-- note: a correlated WITH query reading b one level up and a two levels up
SELECT (SELECT (WITH w AS (SELECT a.x + b.y AS n) SELECT n FROM w) FROM b WHERE b.id = a.id) AS r FROM a;

-- name: quoted_names :many
-- expect: ⊤ ⊤
-- note: "X" and x are two columns of "M"
SELECT "X", x FROM "M";

-- name: quoted_aliases :many
-- expect: ⊤ ⊤
-- note: "Q" and q are two aliases
SELECT "Q"."X", q.x FROM "M" AS "Q", "M" AS q WHERE "Q".id = q.id;

-- name: window_partition :many
-- expect: ⊤ ⊤
-- note: names inside OVER are resolved like the select list
SELECT x, sum(x) OVER (PARTITION BY k) AS s FROM a;

-- name: aggregate_filter :many
-- expect: NN ⊤
-- note: FILTER's names: a.x, b.y, b.k
SELECT count(*) FILTER (WHERE x > 101) AS n, max(y) FILTER (WHERE b.k = 1) AS m FROM a JOIN b USING (id);

-- name: any_subquery :many
-- expect: NN
-- witness: INSERT INTO a (id, x) VALUES (1, -199); INSERT INTO c (id, x) VALUES (1, 1)
-- note: the test is a.x, the subquery's x c.x
SELECT id FROM a WHERE x = ANY (SELECT x - 200 FROM c);

-- name: row_in_subquery :many
-- expect: NN
-- note: the row (a.k, a.id) against b's
SELECT id FROM a WHERE (k, id) IN (SELECT k, id FROM b);

-- name: array_subquery :many
-- expect: NN NN[⊤]
-- note: ARRAY(SELECT ...) is left as written (never NULL, the engine doesn't read it)
SELECT id, ARRAY(SELECT b.y FROM b WHERE b.k = a.k) AS ys FROM a;

-- name: lateral_inside_a_with :many
-- expect: ⊤
-- note: LATERAL inside a WITH query
WITH w AS (SELECT s.n FROM a, LATERAL (SELECT a.x AS n) AS s) SELECT n FROM w;

-- name: set_operation_side_correlated :many
-- expect: ⊤
-- note: a set operation's side in a FROM subquery reads the outer a
SELECT (SELECT max(n) FROM (SELECT a.x AS n UNION ALL SELECT b.y FROM b) AS s) AS r FROM a;

-- name: exists_in_an_on :many
-- expect: NN
-- note: an ON's subquery sees the join's two sides
SELECT a.id FROM a JOIN b ON EXISTS (SELECT 1 FROM c WHERE c.k = a.k AND c.y = b.y);
