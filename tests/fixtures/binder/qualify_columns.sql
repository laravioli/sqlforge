-- name resolution: a qualifier's regression queries (column qualification, stars,
-- USING, WITH, set operations), those PostgreSQL prepares, on schema zz_sqlglot
-- search_path: zz_sqlglot

-- name: qc_4 :many
-- expect: ⊤
-- note: Qualify columns
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x;
SELECT a FROM x;

-- name: qc_7 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT x."a" AS "a" FROM x AS x;
SELECT "a" FROM x;

-- name: qc_12 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT zz.a AS a FROM zz AS zz GROUP BY zz.a ORDER BY a;
SELECT a FROM zz GROUP BY a ORDER BY a;

-- name: qc_17 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT xx.x AS x, yy.p AS p FROM (SELECT xx.x AS x FROM xx AS xx) AS xx CROSS JOIN yy AS yy;
SELECT x, p FROM (SELECT x from xx) xx CROSS JOIN yy;

-- name: qc_20 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT z.a AS a FROM x AS z;
SELECT a FROM x AS z;

-- name: qc_23 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x;
SELECT a AS a FROM x;

-- name: qc_26 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x;
SELECT x.a FROM x;

-- name: qc_29 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x;
SELECT x.a AS a FROM x;

-- name: qc_32 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT x.a AS b FROM x AS x;
SELECT a AS b FROM x;

-- name: qc_36 :many
-- expect: NN NN
-- note: sqlglot's qualify: SELECT 1 AS "1", 2 + 3 AS _col_1 FROM x AS x;
SELECT 1, 2 + 3 FROM x;

-- name: qc_40 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT x.a + x.b AS _col_0 FROM x AS x;
SELECT a + b FROM x;

-- name: qc_43 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT l.a AS a FROM x AS l WHERE l.a IN (SELECT x.a AS a FROM x AS x ORDER BY a);
SELECT l.a FROM x l WHERE a IN (select a FROM x ORDER by a);

-- name: qc_47 :many
-- expect: NN NN
-- note: sqlglot's qualify: SELECT x.a AS a, SUM(x.b) AS _col_1 FROM x AS x WHERE x.a > 1 AND x.b > 1 GROUP BY x.a;
SELECT a, SUM(b) FROM x WHERE a > 1 AND b > 1 GROUP BY a;

-- name: qc_50 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT SUM(x.a) AS c FROM x AS x HAVING SUM(x.a) > 3;
SELECT SUM(a) AS c FROM x HAVING SUM(a) > 3;

-- name: qc_53 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT SUM(x.a) AS a FROM x AS x HAVING SUM(x.a) > 3;
SELECT SUM(a) AS a FROM x HAVING SUM(a) > 3;

-- name: qc_63 :many
-- expect: ⊤
-- witness: INSERT INTO x VALUES (NULL, 5)
-- note: sum(a) is NULL on a group where every a is NULL
-- note: sqlglot's qualify: SELECT SUM(x.a) AS c FROM x AS x HAVING SUM(x.b) > 3;
SELECT SUM(a) AS c FROM x HAVING SUM(b) > 3;

-- name: qc_80 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS j, x.b AS b FROM x AS x ORDER BY j;
SELECT a AS j, b FROM x ORDER BY j;

-- name: qc_83 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS j, x.b AS a FROM x AS x ORDER BY j;
SELECT a AS j, b AS a FROM x ORDER BY 1;

-- name: qc_86 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS j, -x.b AS j FROM x AS x GROUP BY x.a, -x.b ORDER BY 1, -x.b;
SELECT a AS j, -b AS j FROM x GROUP BY 1, 2 ORDER BY 1, -b;

-- name: qc_89 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT SUM(x.a) AS c, SUM(x.b) AS d FROM x AS x ORDER BY c, d;
SELECT SUM(a) AS c, SUM(b) AS d FROM x ORDER BY 1, 2;

-- name: qc_93 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT CAST(x.a AS INT) AS a FROM x AS x ORDER BY a;
SELECT CAST(a AS INT) FROM x ORDER BY a;

-- name: qc_97 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT SUM(x.a) AS _col_0, SUM(x.b) AS c FROM x AS x ORDER BY _col_0, c;
SELECT SUM(a), SUM(b) AS c FROM x ORDER BY 1, 2;

-- name: qc_100 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS j, x.b AS b FROM x AS x GROUP BY x.a, x.b;
SELECT a AS j, b FROM x GROUP BY j, b;

-- name: qc_103 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b FROM x AS x GROUP BY x.a, x.b;
SELECT a, b FROM x GROUP BY 1, 2;

-- name: qc_106 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b FROM x AS x ORDER BY a, b;
SELECT a, b FROM x ORDER BY 1, 2;

-- name: qc_109 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT DISTINCT x.a AS c, x.b AS d FROM x AS x ORDER BY c;
SELECT DISTINCT a AS c, b AS d FROM x ORDER BY 1;

-- name: qc_112 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT 2 AS "2" FROM x AS x GROUP BY 1;
SELECT 2 FROM x GROUP BY 1;

-- name: qc_115 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT 'a' AS a FROM x AS x GROUP BY 1;
SELECT 'a' AS a FROM x GROUP BY 1;

-- name: qc_118 :many
-- expect: NUL
-- note: sqlglot's qualify: SELECT NULL AS a FROM x AS x GROUP BY 1;
SELECT NULL AS a FROM x GROUP BY 1;

-- name: qc_121 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT TRUE AS a FROM x AS x GROUP BY 1;
SELECT TRUE AS a FROM x GROUP BY 1;

-- name: qc_142 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT 2 AS d FROM x AS x GROUP BY 1 ORDER BY d;
SELECT 2 d FROM x GROUP BY 1 ORDER BY 1;

-- name: qc_155 :many
-- expect: NN ⊤
-- note: Unaliased subquery projection referenced by position in ORDER BY
-- note: sqlglot's qualify: SELECT (SELECT 2 AS "2") AS _col_0, x.a AS a FROM x AS x ORDER BY _col_0;
SELECT (SELECT 2), a FROM x ORDER BY 1;

-- name: qc_160 :many
-- expect: NN ⊤
-- note: Unaliased subquery projection referenced by position in GROUP BY
-- note: sqlglot's qualify: SELECT (SELECT 2 AS "2") AS _col_0, x.a AS a FROM x AS x GROUP BY (SELECT 2 AS "2"), x.a;
SELECT (SELECT 2), a FROM x GROUP BY 1, 2;

-- name: qc_165 :many
-- expect: ⊤ ⊤
-- note: Unaliased correlated subquery projection referenced by position
-- note: sqlglot's qualify: SELECT x.a AS a, (SELECT MAX(y.c) AS _col_0 FROM y AS y WHERE y.b = x.b) AS _col_1 FROM x AS x ORDER BY _col_1, a;
SELECT a, (SELECT MAX(y.c) FROM y WHERE y.b = x.b) FROM x ORDER BY 2, 1;

-- name: qc_172 :many
-- expect: ⊤
-- note: GROUP BY c reads the input column y.c before the output column c
-- note: sqlglot's qualify: SELECT SUM(x.a) AS c FROM x AS x JOIN y AS y ON x.b = y.b GROUP BY y.c;
SELECT SUM(x.a) AS c FROM x JOIN y ON x.b = y.b GROUP BY c;

-- name: qc_175 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT COALESCE(x.a) AS d FROM x AS x JOIN y AS y ON x.b = y.b GROUP BY COALESCE(x.a);
SELECT COALESCE(x.a) AS d FROM x JOIN y ON x.b = y.b GROUP BY d;

-- name: qc_207 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b FROM x AS x ORDER BY a;
SELECT a AS a, b FROM x ORDER BY a;

-- name: qc_210 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b FROM x AS x ORDER BY a;
SELECT a, b FROM x ORDER BY a;

-- name: qc_213 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x ORDER BY x.b;
SELECT a FROM x ORDER BY b;

-- name: qc_216 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT SUM(x.a) AS a FROM x AS x ORDER BY SUM(x.a);
SELECT SUM(a) AS a FROM x ORDER BY SUM(a);

-- name: qc_293 :many
-- expect: ⊤
-- note: Input columns take precedence inside Postgres ORDER BY expressions
-- note: sqlglot's qualify: SELECT t.id AS email FROM t AS t ORDER BY t.email || '';
SELECT id AS email FROM t ORDER BY email || '';

-- name: qc_307 :many
-- expect: ⊤
-- note: Parenthesized Postgres ORDER BY names still reference aliases
-- note: sqlglot's qualify: SELECT t.id AS email FROM t AS t ORDER BY email, (email), email;
SELECT id AS email FROM t ORDER BY email, (email), 1;

-- name: qc_321 :many
-- expect: ⊤
-- note: Input columns take precedence inside Postgres DISTINCT ON expressions
-- note: sqlglot's qualify: SELECT DISTINCT ON (t.email || '') t.id AS email FROM t AS t;
SELECT DISTINCT ON (email || '') id AS email FROM t;

-- name: qc_328 :many
-- expect: ⊤
-- note: Standalone DISTINCT ON names still reference aliases
-- note: sqlglot's qualify: SELECT DISTINCT ON (email) t.id AS email FROM t AS t;
SELECT DISTINCT ON (email) id AS email FROM t;

-- name: qc_353 :many
-- expect: NN NN
-- note: sqlglot's qualify: SELECT _0._col_0 AS _col_0, _0._col_1 AS _col_1 FROM (VALUES (1, 2)) AS _0(_col_0, _col_1);
select * from (values (1, 2));

-- name: qc_357 :many
-- expect: NN NN
-- note: sqlglot's qualify: SELECT x._col_0 AS _col_0, x._col_1 AS _col_1 FROM (VALUES (1, 2)) AS x(_col_0, _col_1);
select * from (values (1, 2)) x;

-- name: qc_360 :many
-- expect: NN ⊤
-- note: sqlglot's qualify: SELECT v.a AS a, y.c AS c FROM ((VALUES (1, 2)) AS v(a, d) JOIN y AS y ON v.a = y.b);
SELECT a, c FROM ((VALUES (1, 2)) AS v(a, d) JOIN y ON v.a = y.b);

-- name: qc_435 :many
-- expect: NN NN
-- note: both series have three rows: ROWS FROM pads nothing
-- note: sqlglot's qualify: SELECT t.a AS a, t.b AS b FROM ROWS FROM (GENERATE_SERIES(1, 3), GENERATE_SERIES(10, 12)) AS t(a, b);
SELECT * FROM ROWS FROM (GENERATE_SERIES(1, 3), GENERATE_SERIES(10, 12)) AS t(a, b);

-- name: qc_476 :many
-- expect: NN
-- note: sqlglot's qualify: WITH t AS (SELECT 1 AS c) SELECT t AS t FROM t AS t;
WITH t AS (SELECT 1 AS c) SELECT t FROM t;

-- name: qc_482 :many
-- expect: NN
-- note: x is the outer column t.x (2): a column name of any level comes before the whole row of the alias x
-- note: Postgres resolves outer columns before whole-row references to inner table aliases
-- note: sqlglot's qualify: SELECT (SELECT t.x AS x FROM (SELECT 1 AS y) AS x) AS v FROM (SELECT 2 AS x) AS t;
SELECT (SELECT x FROM (SELECT 1 AS y) AS x) AS v FROM (SELECT 2 AS x) AS t;

-- name: qc_487 :many
-- expect: NN
-- note: no column x anywhere: x is the whole row of the alias x
-- note: sqlglot's qualify: SELECT (SELECT x AS x FROM (SELECT 1 AS y) AS x) AS v FROM (SELECT 2 AS z) AS t;
SELECT (SELECT x FROM (SELECT 1 AS y) AS x) AS v FROM (SELECT 2 AS z) AS t;

-- name: qc_493 :many
-- expect: ⊥
-- note: x is the whole row of (SELECT NULL::int AS y): its one field is NULL, so IS NOT NULL is false and no row is joined
-- note: Postgres subqueries in JOIN ON cannot reference later sources
-- note: sqlglot's qualify: SELECT t.y AS y FROM (SELECT 1 AS y) AS t JOIN (SELECT 2 AS z) AS u ON (SELECT x AS x FROM (SELECT CAST(NULL AS INT) AS y) AS x) IS NOT NULL JOIN (SELECT 3 AS x) AS v ON TRUE;
SELECT t.y FROM (SELECT 1 AS y) AS t JOIN (SELECT 2 AS z) AS u ON (SELECT x FROM (SELECT NULL::INT AS y) AS x) IS NOT NULL JOIN (SELECT 3 AS x) AS v ON TRUE;

-- name: qc_499 :many
-- expect: NN
-- note: x is the column of "U" (2), a side of this join
-- note: Postgres later sources do not make JOIN ON outer columns ambiguous
-- note: sqlglot's qualify: SELECT t.y AS y FROM (SELECT 1 AS y) AS t JOIN (SELECT 2 AS x) AS "U" ON (SELECT "U".x AS x FROM (SELECT 4 AS y) AS x) = 2 JOIN (SELECT 3 AS x) AS v ON TRUE;
SELECT t.y FROM (SELECT 1 AS y) AS t JOIN (SELECT 2 AS x) AS "U" ON (SELECT x FROM (SELECT 4 AS y) AS x) = 2 JOIN (SELECT 3 AS x) AS v ON TRUE;

-- name: qc_505 :many
-- expect: NN
-- note: x is the outer column w.x (5): the ON holds
-- note: Postgres nested JOIN ON subqueries skip invisible sources when resolving outer columns
-- note: sqlglot's qualify: SELECT (SELECT t.y AS y FROM (SELECT 1 AS y) AS t JOIN (SELECT 2 AS z) AS u ON (SELECT (SELECT w.x AS x FROM (SELECT 4 AS y) AS x) AS _col_0) = 5 JOIN (SELECT 3 AS x) AS v ON TRUE) AS r FROM (SELECT 5 AS x) AS w;
SELECT (SELECT t.y FROM (SELECT 1 AS y) AS t JOIN (SELECT 2 AS z) AS u ON (SELECT (SELECT x FROM (SELECT 4 AS y) AS x)) = 5 JOIN (SELECT 3 AS x) AS v ON TRUE) AS r FROM (SELECT 5 AS x) AS w;

-- name: qc_511 :many
-- expect: NN
-- note: the ON sees only t and u: x is the whole row ROW(1), which IS NOT NULL
-- note: Postgres JOIN ON subqueries cannot reference preceding comma-separated join groups
-- note: sqlglot's qualify: SELECT a.y AS y FROM (SELECT CAST(NULL AS INT) AS x, 1 AS y) AS a, (SELECT 2 AS z) AS t JOIN (SELECT 3 AS z) AS u ON (SELECT x AS x FROM (SELECT 1 AS y) AS x) IS NOT NULL;
SELECT a.y FROM (SELECT NULL::INT AS x, 1 AS y) AS a, (SELECT 2 AS z) AS t JOIN (SELECT 3 AS z) AS u ON (SELECT x FROM (SELECT 1 AS y) AS x) IS NOT NULL;

-- name: qc_517 :many
-- expect: NN
-- note: Postgres EXISTS in JOIN ON cannot reference preceding comma-separated sources
-- note: sqlglot's qualify: SELECT 1 AS v FROM (SELECT 2 AS x) AS t, (SELECT 3 AS z) AS u JOIN (SELECT 4 AS w) AS w ON EXISTS(SELECT x AS x FROM (SELECT 1 AS y) AS x);
SELECT 1 AS v FROM (SELECT 2 AS x) AS t, (SELECT 3 AS z) AS u JOIN (SELECT 4 AS w) AS w ON EXISTS (SELECT x FROM (SELECT 1 AS y) AS x);

-- name: qc_523 :many
-- expect: NN
-- note: Postgres EXISTS in a nested join cannot reference sources outside its join group
-- note: sqlglot's qualify: SELECT 1 AS v FROM (SELECT 2 AS x) AS t JOIN ((SELECT 3 AS z) AS u JOIN (SELECT 4 AS w) AS w ON EXISTS(SELECT x AS x FROM (SELECT 1 AS y) AS x)) ON TRUE;
SELECT 1 AS v FROM (SELECT 2 AS x) AS t JOIN ((SELECT 3 AS z) AS u JOIN (SELECT 4 AS w) AS w ON EXISTS (SELECT x FROM (SELECT 1 AS y) AS x)) ON TRUE;

-- name: qc_529 :many
-- expect: NN
-- note: Postgres nested joins resolve visible columns despite matching columns outside the group
-- note: sqlglot's qualify: SELECT 1 AS v FROM (SELECT 2 AS x) AS t JOIN ((SELECT 3 AS z) AS u JOIN (SELECT 4 AS x) AS w ON (SELECT w.x AS x FROM (SELECT 1 AS y) AS x) = 4) ON TRUE;
SELECT 1 AS v FROM (SELECT 2 AS x) AS t JOIN ((SELECT 3 AS z) AS u JOIN (SELECT 4 AS x) AS w ON (SELECT x FROM (SELECT 1 AS y) AS x) = 4) ON TRUE;

-- name: qc_535 :many
-- expect: NN
-- note: Postgres outer columns can come from a nested right join operand
-- note: sqlglot's qualify: SELECT 1 AS v FROM (SELECT 2 AS x) AS t, (SELECT 3 AS z) AS u JOIN ((SELECT 4 AS w) AS w JOIN (SELECT 5 AS x) AS q ON TRUE) ON (SELECT q.x AS x FROM (SELECT 1 AS y) AS x) = 5;
SELECT 1 AS v FROM (SELECT 2 AS x) AS t, (SELECT 3 AS z) AS u JOIN ((SELECT 4 AS w) AS w JOIN (SELECT 5 AS x) AS q ON TRUE) ON (SELECT x FROM (SELECT 1 AS y) AS x) = 5;

-- name: qc_541 :many
-- expect: NN
-- note: Postgres outer columns can come from a nested left join operand
-- note: sqlglot's qualify: SELECT 1 AS v FROM (SELECT 2 AS x) AS t, ((SELECT 3 AS z) AS u JOIN (SELECT 5 AS x) AS q ON TRUE) JOIN (SELECT 4 AS w) AS w ON (SELECT q.x AS x FROM (SELECT 1 AS y) AS x) = 5;
SELECT 1 AS v FROM (SELECT 2 AS x) AS t, ((SELECT 3 AS z) AS u JOIN (SELECT 5 AS x) AS q ON TRUE) JOIN (SELECT 4 AS w) AS w ON (SELECT x FROM (SELECT 1 AS y) AS x) = 5;

-- name: qc_547 :many
-- expect: NN
-- note: the inner ON sees only u and w: x is the outer column o.x (5)
-- note: Postgres nested joins can resolve columns in an enclosing query
-- note: sqlglot's qualify: SELECT (SELECT 1 AS "1" FROM (SELECT 2 AS x) AS t JOIN ((SELECT 3 AS z) AS u JOIN (SELECT 4 AS w) AS w ON (SELECT o.x AS x FROM (SELECT 1 AS y) AS x) = 5) ON TRUE) AS v FROM (SELECT 5 AS x) AS o;
SELECT (SELECT 1 FROM (SELECT 2 AS x) AS t JOIN ((SELECT 3 AS z) AS u JOIN (SELECT 4 AS w) AS w ON (SELECT x FROM (SELECT 1 AS y) AS x) = 5) ON TRUE) AS v FROM (SELECT 5 AS x) AS o;

-- name: qc_553 :many
-- expect: NN
-- note: LATERAL sees t: x is the column t.x
-- note: Postgres LATERAL subqueries see columns of preceding sources, but not their own or later ones
-- note: sqlglot's qualify: SELECT s.x AS x FROM (SELECT 2 AS x) AS t, LATERAL (SELECT t.x AS x FROM (SELECT 1 AS y) AS x) AS s;
SELECT s.x AS x FROM (SELECT 2 AS x) AS t, LATERAL (SELECT x FROM (SELECT 1 AS y) AS x) AS s;

-- name: qc_558 :many
-- expect: NN
-- note: no column x anywhere: x is the whole row of the alias x
-- note: sqlglot's qualify: SELECT l.x AS x FROM LATERAL (SELECT x AS x FROM (SELECT 1 AS y) AS x) AS l;
SELECT l.x AS x FROM LATERAL (SELECT x FROM (SELECT 1 AS y) AS x) AS l;

-- name: qc_563 :many
-- expect: NN NN
-- note: l comes before t and is not LATERAL to it: x in l is the whole row of the alias x
-- note: sqlglot's qualify: SELECT l.x AS a, t.x AS b FROM LATERAL (SELECT x AS x FROM (SELECT 1 AS y) AS x) AS l, (SELECT 2 AS x) AS t;
SELECT l.x AS a, t.x AS b FROM LATERAL (SELECT x FROM (SELECT 1 AS y) AS x) AS l, (SELECT 2 AS x) AS t;

-- name: qc_568 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT (SELECT l.x AS x FROM LATERAL (SELECT t.x AS x FROM (SELECT 1 AS y) AS x) AS l) AS v FROM (SELECT 2 AS x) AS t;
SELECT (SELECT l.x AS x FROM LATERAL (SELECT x FROM (SELECT 1 AS y) AS x) AS l) AS v FROM (SELECT 2 AS x) AS t;

-- name: qc_573 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT (SELECT l.v AS v FROM LATERAL (SELECT t.x AS v FROM (SELECT 1 AS y) AS x) AS l, (SELECT 3 AS x) AS u) AS v FROM (SELECT 2 AS x) AS t;
SELECT (SELECT l.v AS v FROM LATERAL (SELECT x AS v FROM (SELECT 1 AS y) AS x) AS l, (SELECT 3 AS x) AS u) AS v FROM (SELECT 2 AS x) AS t;

-- name: qc_579 :many
-- expect: NN
-- note: Postgres derived tables don't see the columns of their sibling sources
-- note: sqlglot's qualify: SELECT (SELECT l.v AS r FROM (SELECT 3 AS x) AS u, (SELECT t.x AS v FROM (SELECT 1 AS y) AS x) AS l) AS r FROM (SELECT 2 AS x) AS t;
SELECT (SELECT l.v AS r FROM (SELECT 3 AS x) AS u, (SELECT x AS v FROM (SELECT 1 AS y) AS x) AS l) AS r FROM (SELECT 2 AS x) AS t;

-- name: qc_585 :many
-- expect: NN
-- note: Postgres outer column is left as is when qualifying it would bind to an inner source
-- note: sqlglot's qualify: SELECT (SELECT x AS x FROM (SELECT 1 AS y) AS x) AS v FROM (SELECT 2 AS x) AS x;
SELECT (SELECT x FROM (SELECT 1 AS y) AS x) AS v FROM (SELECT 2 AS x) AS x;

-- name: qc_591 :many
-- expect: NN
-- note: Postgres propagated outer columns respect descendant table aliases
-- note: sqlglot's qualify: SELECT (SELECT (SELECT x AS x FROM (SELECT 1 AS y) AS t) AS _col_0 FROM (SELECT 3 AS z) AS x) AS _col_0 FROM (SELECT 2 AS x) AS t;
SELECT (SELECT (SELECT x FROM (SELECT 1 AS y) AS t) FROM (SELECT 3 AS z) AS x) FROM (SELECT 2 AS x) AS t;

-- name: qc_597 :many
-- expect: NN
-- note: Postgres propagated outer columns respect aliases between their owning and resolving scopes
-- note: sqlglot's qualify: SELECT (SELECT (SELECT (SELECT x AS x) AS _col_0 FROM (SELECT 1 AS y) AS t) AS _col_0 FROM (SELECT 3 AS z) AS x) AS _col_0 FROM (SELECT 2 AS x) AS t;
SELECT (SELECT (SELECT (SELECT x) FROM (SELECT 1 AS y) AS t) FROM (SELECT 3 AS z) AS x) FROM (SELECT 2 AS x) AS t;

-- name: qc_603 :many
-- expect: NN
-- note: Postgres propagated outer columns ignore aliases in sibling subqueries
-- note: sqlglot's qualify: SELECT (SELECT (SELECT t.x AS x) + (SELECT t.y AS y FROM (SELECT 1 AS y) AS t) AS _col_0 FROM (SELECT 3 AS z) AS x) AS _col_0 FROM (SELECT 2 AS x) AS t;
SELECT (SELECT (SELECT x) + (SELECT t.y FROM (SELECT 1 AS y) AS t) FROM (SELECT 3 AS z) AS x) FROM (SELECT 2 AS x) AS t;

-- name: qc_615 :many
-- expect: ⊤
-- note: Derived tables
-- note: sqlglot's qualify: SELECT y.a AS a FROM (SELECT x.a AS a FROM x AS x) AS y;
SELECT y.a AS a FROM (SELECT x.a AS a FROM x AS x) AS y;

-- name: qc_618 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT y.a AS a FROM (SELECT x.a AS a FROM x AS x) AS y;
SELECT y.a AS a FROM (SELECT x.a AS a FROM x AS x) AS y(a);

-- name: qc_621 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT y.c AS c FROM (SELECT x.a AS c, x.b AS b FROM x AS x) AS y;
SELECT y.c AS c FROM (SELECT x.a AS a, x.b AS b FROM x AS x) AS y(c);

-- name: qc_624 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT y.a AS a FROM (SELECT x.a AS a FROM x AS x) AS y;
SELECT a FROM (SELECT a FROM x AS x) y;

-- name: qc_627 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT _0.a AS a FROM (SELECT x.a AS a FROM x AS x) AS _0;
SELECT a FROM (SELECT a AS a FROM x);

-- name: qc_630 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT _1.a AS a FROM (SELECT _0.a AS a FROM (SELECT x.a AS a FROM x AS x) AS _0) AS _1;
SELECT a FROM (SELECT a FROM (SELECT a FROM x));

-- name: qc_633 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x JOIN (SELECT x.a AS a, x.b AS b FROM x AS x) AS y ON x.a = y.a;
SELECT x.a FROM x AS x JOIN (SELECT * FROM x) AS y ON x.a = y.a;

-- name: qc_636 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT t1.a AS a FROM x AS t1 /* there is comment */;
SELECT a FROM x as t1 /* there is comment */;

-- name: qc_642 :many
-- expect: ⊤ ⊤
-- note: Joins
-- note: sqlglot's qualify: SELECT x.a AS a, y.c AS c FROM x AS x JOIN y AS y ON x.b = y.b;
SELECT a, c FROM x JOIN y ON x.b = y.b;

-- name: qc_645 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, y.c AS c FROM x AS x, y AS y;
SELECT a, c FROM x, y;

-- name: qc_651 :many
-- expect: ⊤
-- note: Unions
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x UNION SELECT x.a AS a FROM x AS x ORDER BY a;
SELECT a FROM x UNION SELECT a FROM x ORDER BY a;

-- name: qc_654 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x UNION SELECT x.a AS a FROM x AS x UNION SELECT x.a AS a FROM x AS x ORDER BY a;
SELECT a FROM x UNION SELECT a FROM x UNION SELECT a FROM x ORDER BY a;

-- name: qc_657 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT _0.a AS a FROM (SELECT x.a AS a FROM x AS x UNION SELECT x.a AS a FROM x AS x) AS _0 ORDER BY a;
SELECT a FROM (SELECT a FROM x UNION SELECT a FROM x) ORDER BY a;

-- name: qc_661 :many
-- expect: NN
-- note: nested subqueries in union
-- note: sqlglot's qualify: (SELECT x.a AS a FROM x AS x WHERE x.a < 1) UNION (SELECT x.a AS a FROM x AS x WHERE x.a > 2);
((select a from x where a < 1)) UNION ((select a from x where a > 2));

-- name: qc_759 :many
-- expect: ⊤
-- note: Subqueries
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x WHERE x.b IN (SELECT y.c AS c FROM y AS y);
SELECT a FROM x WHERE b IN (SELECT c FROM y);

-- name: qc_763 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT (SELECT y.c AS c FROM y AS y) AS _col_0 FROM x AS x;
SELECT (SELECT c FROM y) FROM x;

-- name: qc_767 :many
-- expect: NN
-- note: sqlglot's qualify: WITH t AS (SELECT 1 AS c) SELECT (SELECT t.c AS c) AS _col_0 FROM t AS t;
WITH t(c) AS (SELECT 1) SELECT (SELECT c) FROM t;

-- name: qc_771 :many
-- expect: NN
-- note: t2 has one row: c1 is t1's 1
-- note: sqlglot's qualify: WITH t1 AS (SELECT 1 AS c1), t2 AS (SELECT 2 AS c2) SELECT (SELECT t1.c1 AS c1 FROM t2 AS t2) AS _col_0 FROM t1 AS t1;
WITH t1(c1) AS (SELECT 1), t2(c2) AS (SELECT 2) SELECT (SELECT c1 FROM t2) FROM t1;

-- name: qc_774 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT _1.a AS a FROM (SELECT x.a AS a FROM x AS x) AS _1 WHERE _1.a IN (SELECT _0.b AS b FROM (SELECT y.b AS b FROM y AS y) AS _0);
SELECT a FROM (SELECT a FROM x) WHERE a IN (SELECT b FROM (SELECT b FROM y));

-- name: qc_783 :many
-- expect: ⊤ NN
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b FROM x AS x WHERE x.b IN (SELECT y.b AS b FROM y AS y);
select * from x where b in ((((select b from y))));

-- name: qc_789 :many
-- expect: NN
-- note: Correlated subqueries
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x WHERE x.b IN (SELECT y.c AS c FROM y AS y WHERE y.b = x.a);
SELECT a FROM x WHERE b IN (SELECT c FROM y WHERE y.b = x.a);

-- name: qc_792 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x WHERE x.b IN (SELECT y.c AS c FROM y AS y WHERE y.b = x.a);
SELECT a FROM x WHERE b IN (SELECT c FROM y WHERE y.b = a);

-- name: qc_795 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x WHERE x.b IN (SELECT x.b AS b FROM y AS x);
SELECT a FROM x WHERE b IN (SELECT b FROM y AS x);

-- name: qc_798 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT i.a AS a FROM x AS i WHERE i.b IN (SELECT j.b AS b FROM y AS j WHERE j.b IN (SELECT k.c AS c FROM y AS k WHERE k.b = j.b));
SELECT a FROM x AS i WHERE b IN (SELECT b FROM y AS j WHERE j.b IN (SELECT c FROM y AS k WHERE k.b = j.b));

-- name: qc_826 :many
-- expect: ⊤ ⊤
-- note: Expand *
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b FROM x AS x;
SELECT * FROM x;

-- name: qc_829 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b FROM x AS x;
SELECT x.* FROM x;

-- name: qc_832 :many
-- expect: ⊤ NN NN ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b, y.b AS b, y.c AS c FROM x AS x JOIN y AS y ON x.b = y.b;
SELECT * FROM x JOIN y ON x.b = y.b;

-- name: qc_835 :many
-- expect: ⊤ NN
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b FROM x AS x JOIN y AS y ON x.b = y.b;
SELECT x.* FROM x JOIN y ON x.b = y.b;

-- name: qc_838 :many
-- expect: ⊤ NN NN ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b, y.b AS b, y.c AS c FROM x AS x JOIN y AS y ON x.b = y.b;
SELECT x.*, y.* FROM x JOIN y ON x.b = y.b;

-- name: qc_841 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT _0.a AS a FROM (SELECT x.a AS a, x.b AS b FROM x AS x) AS _0;
SELECT a FROM (SELECT * FROM x);

-- name: qc_844 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT _0.a AS a FROM (SELECT x.a AS a FROM x AS x) AS _0;
SELECT * FROM (SELECT a FROM x);

-- name: qc_847 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b FROM x AS x GROUP BY x.a, x.b;
SELECT * FROM x GROUP BY 1, 2;

-- name: qc_850 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT s.a AS a, s.b AS b FROM (SELECT x.a AS a, x.b AS b FROM x AS x) AS s;
SELECT * FROM (SELECT * FROM x) AS s(a, b);

-- name: qc_854 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT s.a AS a, s.b AS b FROM (SELECT t.a AS a, t.b AS b FROM t AS t) AS s;
SELECT * FROM (SELECT * FROM t) AS s(a, b);

-- name: qc_962 :many
-- expect: ⊤
-- note: CTEs
-- note: sqlglot's qualify: WITH z AS (SELECT x.a AS a FROM x AS x) SELECT z.a AS a FROM z AS z;
WITH z AS (SELECT x.a AS a FROM x) SELECT z.a AS a FROM z;

-- name: qc_965 :many
-- expect: ⊤
-- note: sqlglot's qualify: WITH z AS (SELECT x.a AS a FROM x AS x) SELECT z.a AS a FROM z AS z;
WITH z(a) AS (SELECT a FROM x) SELECT * FROM z;

-- name: qc_968 :many
-- expect: ⊤
-- note: sqlglot's qualify: WITH z AS (SELECT x.a AS a FROM x AS x) SELECT q.a AS a FROM z AS q;
WITH z AS (SELECT a FROM x) SELECT * FROM z as q;

-- name: qc_971 :many
-- expect: ⊤
-- note: sqlglot's qualify: WITH z AS (SELECT x.a AS a FROM x AS x) SELECT z.a AS a FROM z AS z;
WITH z AS (SELECT a FROM x) SELECT * FROM z;

-- name: qc_974 :many
-- expect: ⊤
-- note: sqlglot's qualify: WITH z AS (SELECT x.a AS a FROM x AS x), q AS (SELECT z.a AS a FROM z AS z) SELECT q.a AS a FROM q AS q;
WITH z AS (SELECT a FROM x), q AS (SELECT * FROM z) SELECT * FROM q;

-- name: qc_977 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: WITH z AS (SELECT x.a AS a, x.b AS b FROM x AS x) SELECT z.a AS a, z.b AS b FROM z AS z UNION SELECT z.a AS a, z.b AS b FROM z AS z ORDER BY a, b;
WITH z AS (SELECT * FROM x) SELECT * FROM z UNION SELECT * FROM z ORDER BY a, b;

-- name: qc_980 :many
-- expect: ⊤
-- note: sqlglot's qualify: WITH z AS (SELECT x.a AS a, x.b AS b FROM x AS x), q AS (SELECT z.b AS b FROM z AS z) SELECT q.b AS b FROM q AS q;
WITH z AS (SELECT * FROM x), q AS (SELECT b FROM z) SELECT b FROM q;

-- name: qc_983 :many
-- expect: ⊤
-- note: sqlglot's qualify: WITH z AS ((SELECT x.b AS b FROM x AS x UNION ALL SELECT y.b AS b FROM y AS y) ORDER BY b) SELECT z.b AS b FROM z AS z;
WITH z AS ((SELECT b FROM x UNION ALL SELECT b FROM y) ORDER BY b) SELECT * FROM z;

-- name: qc_986 :many
-- expect: NN
-- note: sqlglot's qualify: WITH cte AS (SELECT 1 AS x) SELECT cte.a AS a FROM cte AS cte(a);
WITH cte(x) AS (SELECT 1) SELECT * FROM cte AS cte(a);

-- name: qc_989 :many
-- expect: NN NN
-- note: sqlglot's qualify: WITH cte AS (SELECT 1 AS x, 2 AS y) SELECT cte.a AS a, cte.y AS y FROM cte AS cte(a);
WITH cte(x, y) AS (SELECT 1, 2) SELECT cte.* FROM cte AS cte(a);

-- name: qc_993 :many
-- engine: bypass
-- note: Cannot pop table column aliases for recursive ctes (redshift).
-- note: sqlglot's qualify: WITH RECURSIVE cte(x) AS (SELECT 1 AS x), cte2(y) AS (SELECT 2 AS y) SELECT cte.x AS x, cte2.y AS y FROM cte AS cte, cte2 AS cte2;
WITH RECURSIVE cte(x) AS (SELECT 1), cte2(y) AS (SELECT 2) SELECT * FROM cte, cte2;

-- name: qc_1003 :many
-- expect: ⊤
-- note: sqlglot's qualify: WITH test AS (SELECT t1.c1 AS c1 FROM t1 AS t1) SELECT test.c1 AS c1 FROM test AS test;
WITH tesT AS (SELECT c1 FROM t1) SELECT c1 FROM test;

-- name: qc_1112 :many
-- expect: NN
-- note: Using
-- note: sqlglot's qualify: SELECT x.b AS b FROM x AS x JOIN y AS y ON x.b = y.b;
SELECT x.b FROM x JOIN y USING (b);

-- name: qc_1120 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT x.b AS b FROM x AS x JOIN y AS y ON x.b = y.b JOIN z AS z ON COALESCE(x.b, y.b) = z.b;
SELECT x.b FROM x JOIN y USING (b) JOIN z USING (b);

-- name: qc_1123 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT COALESCE(x2.b, y2.b) AS b FROM x AS x2 JOIN y AS y2 ON x2.b = y2.b;
SELECT b FROM x AS x2 JOIN y AS y2 USING (b);

-- name: qc_1126 :many
-- expect: ⊥
-- note: the merged b is x.b, equal to y.b: b = 1 and y.b = 2 never hold together
-- note: sqlglot's qualify: SELECT COALESCE(x.b, y.b) AS b FROM x AS x JOIN y AS y ON x.b = y.b WHERE COALESCE(x.b, y.b) = 1 AND y.b = 2;
SELECT b FROM x JOIN y USING (b) WHERE b = 1 and y.b = 2;

-- name: qc_1129 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT COALESCE(x.b, y.b, z.b) AS b FROM x AS x JOIN y AS y ON x.b = y.b JOIN z AS z ON COALESCE(x.b, y.b) = z.b;
SELECT b FROM x JOIN y USING (b) JOIN z USING (b);

-- name: qc_1137 :many
-- expect: ⊤ ⊤ NN ⊤ ⊤
-- note: USING columns after a comma join keep their position
-- note: sqlglot's qualify: SELECT w.d AS d, w.e AS e, x.a AS a, COALESCE(x.b, y.b) AS b, y.c AS c FROM w AS w, x AS x JOIN y AS y ON x.b = y.b;
SELECT * FROM w, x JOIN y USING (b);

-- name: qc_1140 :many
-- expect: ⊤ NN
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b FROM x AS x JOIN y AS y ON x.b = y.b;
SELECT x.* FROM x JOIN y USING(b);

-- name: qc_1143 :many
-- expect: ⊤ NN NN ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, x.b AS b, y.b AS b, y.c AS c FROM x AS x JOIN y AS y ON x.b = y.b;
SELECT x.*, y.* FROM x JOIN y USING(b);

-- name: qc_1146 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT y.b AS b, y.c AS c FROM x AS x LEFT JOIN y AS y ON x.b = y.b;
SELECT y.* FROM x LEFT JOIN y USING(b);

-- name: qc_1153 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT COALESCE(x.b, y.b) AS b FROM x AS x JOIN y AS y ON x.b = y.b;
SELECT b FROM x JOIN y USING(b);

-- name: qc_1156 :many
-- expect: NN ⊤
-- note: sqlglot's qualify: SELECT COALESCE(x.b, y.b) AS b, y.c AS c FROM x AS x JOIN y AS y ON x.b = y.b;
SELECT b, c FROM x JOIN y USING(b);

-- name: qc_1159 :many
-- expect: NN NN
-- note: sqlglot's qualify: SELECT COALESCE(y.b, z.b) AS b, COALESCE(y.c, z.c) AS c FROM y AS y JOIN z AS z ON y.b = z.b AND y.c = z.c;
SELECT b, c FROM y JOIN z USING(b, c);

-- name: qc_1162 :many
-- expect: NN NN
-- note: sqlglot's qualify: SELECT COALESCE(y.b, z.b) AS b, COALESCE(y.c, z.c) AS c FROM y AS y JOIN z AS z ON y.b = z.b AND y.c = z.c;
SELECT * FROM y JOIN z USING(b, c);

-- name: qc_1165 :many
-- expect: NN NN
-- witness: INSERT INTO y VALUES (2, 3); INSERT INTO z VALUES (2, 3)
-- note: sqlglot's qualify: SELECT COALESCE(y.b, z.b) AS b, COALESCE(y.c, z.c) AS c FROM y AS y JOIN z AS z ON y.b = z.b AND y.c = z.c WHERE COALESCE(y.b, z.b) = 2 AND COALESCE(y.c, z.c) = 3;
SELECT * FROM y JOIN z USING(b, c) WHERE b = 2 AND c = 3;

-- name: qc_1188 :many
-- expect: NN
-- note: sqlglot's qualify: WITH m AS (SELECT 1 AS a), n AS (SELECT 1 AS b) SELECT COALESCE(m.a, foo.a) AS a FROM m AS m JOIN n AS foo(a) ON m.a = foo.a;
WITH m(a) AS (SELECT 1), n(b) AS (SELECT 1) SELECT * FROM m JOIN n AS foo(a) USING (a);

-- name: qc_1192 :many
-- expect: NN NN ⊤ ⊤ ⊤
-- note: t1's date matches neither t2's nor t3's: each value is NULL on some row
-- note: coalesce the USING clause's columns (3 joins, 2 join columns)
-- note: sqlglot's qualify: WITH t1 AS (SELECT 'x' AS id, CAST('2024-01-01' AS DATE) AS foo, 000 AS value), t2 AS (SELECT 'x' AS id, CAST('2024-02-02' AS DATE) AS foo, 123 AS value), t3 AS (SELECT 'x' AS id, CAST('2024-02-02' AS DATE) AS foo, 456 AS value) SELECT COALESCE(t1.id, t2.id, t3.id) AS id, COALESCE(t1.foo, t2.foo, t3.foo) AS foo, t1.value AS value, t2.value AS value, t3.value AS value FROM t1 AS t1 FULL OUTER JOIN t2 AS t2 ON t1.id = t2.id AND t1.foo = t2.foo FULL OUTER JOIN t3 AS t3 ON COALESCE(t1.id, t2.id) = t3.id AND COALESCE(t1.foo, t2.foo) = t3.foo;
WITH t1 AS (SELECT 'x' AS id, DATE '2024-01-01' AS foo, 000 AS value), t2 AS (SELECT 'x' AS id, DATE '2024-02-02' AS foo, 123 AS value), t3 AS (SELECT 'x' AS id, DATE '2024-02-02' AS foo, 456 AS value) SELECT * FROM t1 FULL OUTER JOIN t2 USING(id, foo) FULL OUTER JOIN t3 USING(id, foo);

-- name: qc_1196 :many
-- expect: NN NN NN
-- note: coalesce the USING clause's columns (3 joins, 3 join columns)
-- note: sqlglot's qualify: WITH t1 AS (SELECT 'x' AS id, CAST('2024-01-01' AS DATE) AS foo, 000 AS value), t2 AS (SELECT 'x' AS id, CAST('2024-02-02' AS DATE) AS foo, 123 AS value), t3 AS (SELECT 'x' AS id, CAST('2024-02-02' AS DATE) AS foo, 456 AS value) SELECT COALESCE(t1.id, t2.id, t3.id) AS id, COALESCE(t1.foo, t2.foo, t3.foo) AS foo, COALESCE(t1.value, t2.value, t3.value) AS value FROM t1 AS t1 FULL OUTER JOIN t2 AS t2 ON t1.id = t2.id AND t1.foo = t2.foo AND t1.value = t2.value FULL OUTER JOIN t3 AS t3 ON COALESCE(t1.id, t2.id) = t3.id AND COALESCE(t1.foo, t2.foo) = t3.foo AND COALESCE(t1.value, t2.value) = t3.value;
WITH t1 AS (SELECT 'x' AS id, CAST('2024-01-01' AS DATE) AS foo, 000 AS value), t2 AS (SELECT 'x' AS id, CAST('2024-02-02' AS DATE) AS foo, 123 AS value), t3 AS (SELECT 'x' AS id, CAST('2024-02-02' AS DATE) AS foo, 456 AS value) SELECT * FROM t1 FULL OUTER JOIN t2 USING (id, foo, value) FULL OUTER JOIN t3 USING (id, foo, value);

-- name: qc_1200 :many
-- expect: NN NN ⊤ ⊤ ⊤ ⊤
-- note: the four dates leave each value NULL on some row
-- note: coalesce the USING clause's columns (4 joins, 2 join columns)
-- note: sqlglot's qualify: WITH t1 AS (SELECT 'x' AS id, CAST('2024-01-01' AS DATE) AS foo, 000 AS value), t2 AS (SELECT 'x' AS id, CAST('2024-02-02' AS DATE) AS foo, 123 AS value), t3 AS (SELECT 'x' AS id, CAST('2024-02-02' AS DATE) AS foo, 456 AS value), t4 AS (SELECT 'x' AS id, CAST('2024-03-03' AS DATE) AS foo, 789 AS value) SELECT COALESCE(t1.id, t2.id, t3.id, t4.id) AS id, COALESCE(t1.foo, t2.foo, t3.foo, t4.foo) AS foo, t1.value AS value, t2.value AS value, t3.value AS value, t4.value AS value FROM t1 AS t1 FULL OUTER JOIN t2 AS t2 ON t1.id = t2.id AND t1.foo = t2.foo FULL OUTER JOIN t3 AS t3 ON COALESCE(t1.id, t2.id) = t3.id AND COALESCE(t1.foo, t2.foo) = t3.foo FULL OUTER JOIN t4 AS t4 ON COALESCE(t1.id, t2.id, t3.id) = t4.id AND COALESCE(t1.foo, t2.foo, t3.foo) = t4.foo;
WITH t1 AS (SELECT 'x' AS id, CAST('2024-01-01' AS DATE) AS foo, 000 AS value), t2 AS (SELECT 'x' AS id, CAST('2024-02-02' AS DATE) AS foo, 123 AS value), t3 AS (SELECT 'x' AS id, CAST('2024-02-02' AS DATE) AS foo, 456 AS value), t4 AS (SELECT 'x' AS id, CAST('2024-03-03' AS DATE) AS foo, 789 AS value) SELECT * FROM t1 FULL OUTER JOIN t2 USING (id, foo) FULL OUTER JOIN t3 USING (id, foo) FULL OUTER JOIN t4 USING (id, foo);

-- name: qc_1215 :many
-- expect: NN
-- note: Natural join
-- note: sqlglot's qualify: SELECT COALESCE(x.b, y.b) AS b FROM x AS x JOIN y AS y ON x.b = y.b;
SELECT b FROM x NATURAL JOIN y;

-- name: qc_1222 :many
-- expect: ⊤
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x JOIN z AS z ON x.b = z.b;
SELECT a FROM x NATURAL JOIN z;

-- name: qc_1227 :many
-- expect: NN
-- note: Chained NATURAL JOINs intersect against all columns accumulated so far, so the
-- note: sqlglot's qualify: SELECT COALESCE(x.b, y.b, z.b) AS b FROM x AS x JOIN y AS y ON x.b = y.b JOIN z AS z ON COALESCE(x.b, y.b) = z.b AND y.c = z.c;
SELECT b FROM x NATURAL JOIN y NATURAL JOIN z;

-- name: qc_1233 :many
-- expect: ⊤ ⊤
-- note: x and w share no column: NATURAL LEFT JOIN is ON TRUE, NULL only when w is empty
-- note: No common columns: there is no USING list to expand into, so NATURAL is left
-- note: sqlglot's qualify: SELECT x.a AS a, w.d AS d FROM x AS x NATURAL LEFT JOIN w AS w;
SELECT a, d FROM x NATURAL LEFT JOIN w;

-- name: qc_1387 :many
-- expect: ⊤ NN
-- note: ORDER BY in window function
-- note: sqlglot's qualify: SELECT x.a + 1 AS a, ROW_NUMBER() OVER (PARTITION BY x.b ORDER BY x.a) AS row_num FROM x AS x ORDER BY a, row_num;
SELECT a + 1 AS a, ROW_NUMBER() OVER (PARTITION BY b ORDER BY a) AS row_num FROM x ORDER BY a, row_num;

-- name: qc_1528 :many
-- engine: bypass
-- note: we can't expand aliases corresponding to recursive CTE columns (CTE names output columns)
-- note: sqlglot's qualify: WITH RECURSIVE t(c) AS (SELECT 1 AS c UNION ALL SELECT t.c + 1 AS c FROM t AS t WHERE t.c <= 10) SELECT t.c AS c FROM t AS t;
WITH RECURSIVE t(c) AS (SELECT 1 AS c UNION ALL SELECT c + 1 AS c FROM t WHERE c <= 10) SELECT c FROM t;

-- name: qc_1533 :many
-- engine: bypass
-- note: we can't expand aliases corresponding to recursive CTE columns (CTE doesn't name output columns)
-- note: sqlglot's qualify: WITH RECURSIVE t AS (SELECT 1 AS c UNION ALL SELECT t.c + 1 AS c FROM t AS t WHERE t.c <= 10) SELECT t.c AS c FROM t AS t;
WITH RECURSIVE t AS (SELECT 1 AS c UNION ALL SELECT c + 1 AS c FROM t WHERE c <= 10) SELECT c FROM t;

-- name: qc_1537 :many
-- expect: ⊤
-- note: expand DISTINCT ON ordinals / projection names
-- note: sqlglot's qualify: SELECT DISTINCT ON (new_col, t1.b + 1, new_col) t1.a AS new_col FROM x AS t1 ORDER BY new_col;
SELECT DISTINCT ON (new_col, b + 1, 1) t1.a AS new_col FROM x AS t1 ORDER BY new_col;

-- name: qc_1562 :many
-- expect: ⊤ ⊤
-- note: ORDER BY aggregate argument shares the projection alias
-- note: sqlglot's qualify: SELECT x.a AS a, SUM(x.b) AS b FROM x AS x GROUP BY x.a ORDER BY b;
SELECT a, SUM(b) AS b FROM x GROUP BY a ORDER BY SUM(b);

-- name: qc_1566 :many
-- expect: NN
-- note: qualify columns for Aggregate Functions and DISTINCT
-- note: sqlglot's qualify: SELECT COALESCE(COUNT(DISTINCT x.a)) AS a FROM x AS x;
SELECT COALESCE(COUNT(DISTINCT a)) AS a FROM x;

-- name: qc_1593 :many
-- expect: ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, y.c AS c FROM (x AS x LEFT JOIN y AS y ON x.a = y.c);
SELECT a, c FROM (x LEFT JOIN y ON a = c);

-- name: qc_1610 :many
-- expect: NN ⊤ ⊤ NN
-- note: sqlglot's qualify: SELECT _0.a AS a, _0.b AS b, y.b AS b, y.c AS c FROM ((SELECT x.a AS a, x.b AS b FROM x AS x) AS _0 INNER JOIN y AS y ON _0.a = y.c);
SELECT * FROM ((SELECT * FROM x) INNER JOIN y ON a = c);

-- name: qc_1613 :many
-- expect: ⊤ ⊤ ⊤
-- note: sqlglot's qualify: SELECT s.a AS a, w.d AS d, w.e AS e FROM (SELECT x.a AS a FROM x AS x) AS s CROSS JOIN w AS w;
SELECT * FROM (SELECT a FROM x) AS s CROSS JOIN w;

-- name: qc_1619 :many
-- expect: ⊤ ⊤ ⊤
-- note: sqlglot's qualify: SELECT j.a AS a, j.b AS b, j.c AS c FROM (SELECT _0.a AS a, y.b AS b, y.c AS c FROM (SELECT x.a AS a FROM x AS x) AS _0 CROSS JOIN y AS y) AS j;
SELECT * FROM ((SELECT a FROM x) CROSS JOIN y) AS j;

-- name: qc_1622 :many
-- expect: ⊤ ⊤ ⊤ ⊤ ⊤
-- note: sqlglot's qualify: SELECT j.a AS a, j.b AS b, j.d AS d, j.e AS e, j.c AS c FROM (SELECT x.a AS a, x.b AS b, w.d AS d, w.e AS e, s.c AS c FROM x AS x CROSS JOIN w AS w CROSS JOIN (SELECT y.c AS c FROM y AS y) AS s) AS j;
SELECT * FROM ((x CROSS JOIN w) CROSS JOIN (SELECT c FROM y) AS s) AS j;

-- name: qc_1625 :many
-- expect: ⊤ ⊤ ⊤ ⊤ ⊤
-- note: sqlglot's qualify: SELECT j.a AS a, j.b AS b, j.d AS d, j.e AS e, j.c AS c FROM (SELECT i.a AS a, i.b AS b, i.d AS d, i.e AS e, s.c AS c FROM (SELECT x.a AS a, x.b AS b, w.d AS d, w.e AS e FROM x AS x CROSS JOIN w AS w) AS i CROSS JOIN (SELECT y.c AS c FROM y AS y) AS s) AS j;
SELECT * FROM ((x CROSS JOIN w) AS i CROSS JOIN (SELECT c FROM y) AS s) AS j;

-- name: qc_1628 :many
-- expect: ⊤ ⊤ ⊤ ⊤
-- note: sqlglot's qualify: SELECT j.a AS a, j.d AS d, j.e AS e, j.c AS c FROM (SELECT _0.a AS a, k.d AS d, k.e AS e, k.c AS c FROM (SELECT x.a AS a FROM x AS x) AS _0 CROSS JOIN (SELECT w.d AS d, w.e AS e, s.c AS c FROM w AS w CROSS JOIN (SELECT y.c AS c FROM y AS y) AS s) AS k) AS j;
SELECT * FROM ((SELECT a FROM x) CROSS JOIN (w CROSS JOIN (SELECT c FROM y) AS s) AS k) AS j;

-- name: qc_1631 :many
-- expect: ⊤ ⊤ ⊤
-- note: sqlglot's qualify: SELECT x.a AS a, y.b AS b, z.c AS c FROM x AS x LEFT JOIN (y AS y INNER JOIN z AS z ON y.c = z.c) ON x.b = y.b;
SELECT x.a, y.b, z.c FROM x LEFT JOIN (y INNER JOIN z ON y.c = z.c) ON x.b = y.b;

-- name: qc_1634 :many
-- expect: NN ⊤ ⊤ NN
-- note: sqlglot's qualify: SELECT _0.a AS a, _0.b AS b, _1.b AS b, _1.c AS c FROM ((SELECT x.a AS a, x.b AS b FROM x AS x) AS _0 INNER JOIN (SELECT y.b AS b, y.c AS c FROM y AS y) AS _1 ON _0.a = _1.c);
SELECT * FROM ((SELECT * FROM x) INNER JOIN (SELECT * FROM y) ON a = c);

-- name: qc_1638 :many
-- expect: ⊤ ⊤ ⊤ ⊤
-- note: outer star over derived table with duplicate output names is left unexpanded
-- note: sqlglot's qualify: SELECT * FROM (SELECT x.a AS a, x.b AS b, y.b AS b, y.c AS c FROM x AS x CROSS JOIN y AS y) AS s;
SELECT * FROM (SELECT * FROM x CROSS JOIN y) AS s;

-- name: qc_1642 :many
-- expect: ⊤ ⊤ ⊤ ⊤
-- note: qualified outer star over derived table with duplicate output names is left unexpanded
-- note: sqlglot's qualify: SELECT s.* FROM (SELECT x.a AS a, x.b AS b, y.b AS b, y.c AS c FROM x AS x CROSS JOIN y AS y) AS s;
SELECT s.* FROM (SELECT * FROM x CROSS JOIN y) AS s;

-- name: qc_1646 :many
-- expect: ⊤ ⊤
-- note: outer star over derived table with distinct output names is expanded normally
-- note: sqlglot's qualify: SELECT s.a AS a, s.c AS c FROM (SELECT x.a AS a, y.c AS c FROM x AS x CROSS JOIN y AS y) AS s;
SELECT * FROM (SELECT a, c FROM x CROSS JOIN y) AS s;

-- name: qc_1650 :many
-- expect: ⊤ ⊤ ⊤ ⊤
-- note: nested outer stars over duplicate output names are left unexpanded at each level
-- note: sqlglot's qualify: SELECT * FROM (SELECT * FROM (SELECT x.a AS a, x.b AS b, y.b AS b, y.c AS c FROM x AS x CROSS JOIN y AS y) AS s) AS t;
SELECT * FROM (SELECT * FROM (SELECT * FROM x CROSS JOIN y) AS s) AS t;

-- name: qc_1654 :many
-- expect: ⊤ ⊤
-- note: user-authored duplicate aliases in a derived table are preserved, not clobbered
-- note: sqlglot's qualify: SELECT * FROM (SELECT x.a AS k, x.a AS k FROM x AS x) AS s;
SELECT * FROM (SELECT a AS k, a AS k FROM x) AS s;

-- name: qc_1658 :many
-- expect: ⊤ ⊤ ⊤ ⊤ ⊤
-- note: mixed star and explicit projection in a derived table with duplicate output names is preserved
-- note: sqlglot's qualify: SELECT * FROM (SELECT x.a AS a, x.b AS b, y.b AS b, y.c AS c, x.a AS extra FROM x AS x CROSS JOIN y AS y) AS s;
SELECT * FROM (SELECT *, a AS extra FROM x CROSS JOIN y) AS s;

-- name: qc_1661 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT y.b AS b FROM ((SELECT x.a AS a FROM x AS x) AS _0 INNER JOIN y AS y ON _0.a = y.b);
SELECT b FROM ((SELECT a FROM x) INNER JOIN y ON a = b);

-- name: qc_1667 :many
-- expect: NN
-- note: sqlglot's qualify: SELECT x.a AS a FROM x AS x INNER JOIN y AS y ON x.a = y.c INNER JOIN z AS z ON x.a = z.c;
SELECT x.a FROM x INNER JOIN y ON x.a = c INNER JOIN z ON x.a = z.c;
