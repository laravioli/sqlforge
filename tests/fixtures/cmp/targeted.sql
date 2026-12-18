-- one query per simplification rule, with the answer of a perfect engine

-- name: A1 :many
-- expect: ⊤
-- note: remove_complements (b OR NOT b) on padded column
SELECT (y.b1 OR NOT y.b1) AS c FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k;

-- name: A2 :many
-- expect: ⊤
-- note: remove_complements (b AND NOT b) on padded column
SELECT (y.b1 AND NOT y.b1) AS c FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k;

-- name: A3 :many
-- expect: ⊤
-- note: _simplify_comparison x=3 AND x<>3 on padded column
SELECT (y.i1 = 3 AND y.i1 <> 3) AS c FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k;

-- name: A4 :many
-- expect: ⊤
-- note: _simplify_comparison x<1 AND x>5 on padded column
SELECT (y.i1 < 1 AND y.i1 > 5) AS c FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k;

-- name: A5 :many
-- expect: ⊤
-- note: absorb_and_eliminate (p AND b) OR (p AND NOT b)
SELECT ((x.b1 AND y.b1) OR (x.b1 AND NOT y.b1)) AS c FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k;

-- name: A6 :many
-- expect: ⊤
-- note: complement in CASE condition
SELECT CASE WHEN y.b1 OR NOT y.b1 THEN 'x' END AS c FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k;

-- name: A7 :many
-- expect: ⊤
-- note: contradiction under NOT in CASE condition
SELECT CASE WHEN NOT (y.i1 = 3 AND y.i1 <> 3) THEN 1 END AS c FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k;

-- name: A8 :many
-- expect: ⊤
-- note: nonnull flows through a derived table
SELECT (s.v = 3 AND s.v <> 3) AS c FROM (SELECT y.i1 AS v FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k) AS s;

-- name: A9 :many
-- expect: ⊤
-- note: nonnull flows through a CTE
WITH s AS (SELECT y.b1 AS v FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k) SELECT (s.v OR NOT s.v) AS c FROM s;

-- name: A10 :many
-- expect: ⊤
-- note: view body (prepare_view) v_left.case_taut
SELECT case_taut FROM cmp.v_left;

-- name: A11 :many
-- expect: ⊤
-- note: RIGHT JOIN, left side padded
SELECT (x.b1 OR NOT x.b1) AS c FROM cmp.t1 x RIGHT JOIN cmp.t2 y ON x.k = y.k;

-- name: A12 :many
-- expect: ⊤ ⊤
-- note: FULL JOIN, both sides padded
SELECT (x.i1 = 1 AND x.i1 > 5) AS c, (y.i1 = 1 AND y.i1 > 5) AS d FROM cmp.t1 x FULL JOIN cmp.t2 y ON x.k = y.k;

-- name: A13 :many
-- expect: ⊤
-- note: LATERAL item reading a padded column
SELECT l.c FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k CROSS JOIN LATERAL (SELECT (y.b1 OR NOT y.b1) AS c) AS l;

-- name: A14 :many
-- expect: ⊤
-- note: COALESCE over a folded complement
SELECT COALESCE(y.b1 OR NOT y.b1, NULL) AS c FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k;

-- name: B1 :many
-- expect: NN
-- note: WHERE b OR NOT b (folded to TRUE, WHERE dropped)
SELECT y.id FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k WHERE y.b1 OR NOT y.b1;

-- name: B2 :many
-- expect: NN
-- note: WHERE (p AND b) OR (p AND NOT b) -> p
SELECT y.id FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k WHERE (x.b1 AND y.b1) OR (x.b1 AND NOT y.b1);

-- name: B3 :many
-- expect: NN
-- note: WHERE b OR (NOT b AND p) -> b OR p
SELECT y.id FROM cmp.t1 x LEFT JOIN cmp.t2 y ON x.k = y.k WHERE y.b1 OR (NOT y.b1 AND x.b1);

-- name: B4 :many
-- expect: NN
-- note: inner JOIN ON b OR NOT b -> CROSS JOIN
SELECT z.id FROM cmp.t3 w LEFT JOIN cmp.t1 z ON w.k = z.k JOIN cmp.t2 y ON (z.b1 OR NOT z.b1);

-- name: C1 :many
-- expect: NN
-- note: BETWEEN SYMMETRIC + equality -> WHERE FALSE
SELECT x.id FROM cmp.t1 x WHERE x.i1 BETWEEN SYMMETRIC 10 AND 1 AND x.i1 = 3;

-- name: C2 :many
-- expect: ⊤
-- note: BETWEEN SYMMETRIC in CASE condition
SELECT CASE WHEN x.i1 BETWEEN SYMMETRIC 10 AND 1 AND x.i1 = 3 THEN NULL ELSE 1 END AS c FROM cmp.t1 x;

-- name: C3 :many
-- expect: NN
-- note: BETWEEN SYMMETRIC + strict bound -> WHERE FALSE
SELECT x.id FROM cmp.t1 x WHERE x.i1 BETWEEN SYMMETRIC 10 AND 1 AND x.i1 < 5;

-- name: D1 :many
-- expect: NN
-- note: 'a' < 'B' folded to FALSE (DB collation en-US: TRUE)
SELECT x.id FROM cmp.t1 x WHERE 'a' < 'B';

-- name: D2 :many
-- expect: ⊤
-- note: 'a' < 'B' depends on the database's collation, which the schema doesn't fix: false under C (c always NULL), true under en_US.utf8, the test database's (c = x.id): no run on it shows the NULL
-- unwitnessable: column 1: ⊤ without a NULL
SELECT CASE WHEN 'a' < 'B' THEN x.id END AS c FROM cmp.t1 x;

-- name: E1 :many
-- expect: NN
-- note: CONCAT of literals folded
SELECT CONCAT('a', 'b') AS c;

-- name: E2 :many
-- expect: NN
-- note: constant CASE condition 1 = 2
-- note: the engine compares no constants (1 = 2)
SELECT CASE WHEN 1 = 2 THEN NULL ELSE x.id END AS c FROM cmp.t1 x;

-- name: E3 :many
-- expect: NN
-- note: constant CASE condition 1 < 2
-- note: the engine compares no constants (1 < 2)
SELECT CASE WHEN 1 < 2 THEN x.id END AS c FROM cmp.t1 x;

-- name: E4 :many
-- expect: ⊥
-- note: WHERE 1 = 2
-- note: the engine compares no constants (1 = 2)
SELECT x.id FROM cmp.t1 x WHERE 1 = 2;

-- name: E5 :many
-- expect: ⊥
-- note: contradiction on a non padded NOT NULL column
-- note: the engine compares no values (i1 = 3 AND i1 > 5)
SELECT x.id FROM cmp.t1 x WHERE x.i1 = 3 AND x.i1 > 5;

-- name: E6 :many
-- expect: ⊥
-- note: range contradiction on a NOT NULL column
-- note: the engine compares no values (i1 < 1 AND i1 > 5)
SELECT x.id FROM cmp.t1 x WHERE x.i1 < 1 AND x.i1 > 5;

-- name: E7 :many
-- expect: NN
-- note: DATE_TRUNC of a date literal
SELECT DATE_TRUNC('month', DATE '2020-01-15') AS c;

-- name: F1 :many
-- expect: ⊤ NN
-- note: BETWEEN (engine _between vs rewrite_between)
SELECT (x.i2 BETWEEN 1 AND 3) AS c, (x.i1 BETWEEN 1 AND 3) AS d FROM cmp.t1 x;

-- name: F2 :many
-- expect: ⊤ NN
-- note: NOT NOT
SELECT NOT NOT x.b2 AS c, NOT NOT x.b1 AS d FROM cmp.t1 x;

-- name: F3 :many
-- expect: NN ⊤
-- note: simplify_equality x + 1 = 3
SELECT (x.i1 + 1 = 3) AS c, (x.i2 + 1 = 3) AS d FROM cmp.t1 x;

-- name: F4 :many
-- expect: NN ⊤
-- note: DPipe of literals
SELECT x.s1 || 'a' || 'b' AS c, x.s2 || 'a' AS d FROM cmp.t1 x;

-- name: F5 :many
-- expect: ⊤
-- note: complement on a nullable column (no nonnull flag)
SELECT (x.b2 OR NOT x.b2) AS c FROM cmp.t1 x;

-- name: F6 :many
-- expect: NN
-- note: complement on a NOT NULL column, no outer join (fold is right)
SELECT (x.b1 OR NOT x.b1) AS c FROM cmp.t1 x;

-- name: F7 :many
-- expect: ⊥
-- note: contradiction on nullable column x = 3 AND x <> 3 in WHERE
SELECT x.id FROM cmp.t1 x WHERE x.i2 = 3 AND x.i2 <> 3;

-- name: F8 :many
-- expect: ⊥
-- note: b AND NOT b in WHERE
SELECT x.id FROM cmp.t1 x WHERE x.b1 AND NOT x.b1;
