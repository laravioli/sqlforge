-- field reads through scopes on nested composites
-- dropped (PostgreSQL rejects them): tc_002: could not identify column "r" in record data type

-- name: tc_000 :many
-- expect: NN ⊤
-- note: 1 level, NOT NULL field
SELECT (s.r).id, (s.r).x FROM (SELECT t AS r FROM fz.t) s;

-- name: tc_001 :many
-- expect: NN ⊤
-- note: 2 levels
SELECT ((q.w).r).id, ((q.w).r).x FROM (SELECT s AS w FROM (SELECT t AS r FROM fz.t) s) q;

-- name: tc_003 :many
-- expect: NN
-- note: inner WHERE proves field
SELECT (s.r).x FROM (SELECT t AS r FROM fz.t WHERE t.x IS NOT NULL) s;

-- name: tc_004 :many
-- expect: NN
-- note: inner WHERE, read 2 levels up
SELECT ((q.w).r).x FROM (SELECT s AS w FROM (SELECT t AS r FROM fz.t WHERE t.x IS NOT NULL) s) q;

-- name: tc_005 :many
-- expect: ⊤
-- note: LEFT JOIN padded row
SELECT (s.r).id FROM (SELECT u2 AS r FROM fz.u LEFT JOIN fz.u AS u2 ON u.id = u2.y) s;

-- name: tc_006 :many
-- expect: NN NN
-- note: padded row + outer IS NOT NULL
SELECT (s.r).id, (s.r).y FROM (SELECT u2 AS r FROM fz.u LEFT JOIN fz.u AS u2 ON u.id = u2.y) s WHERE s.r IS NOT NULL;

-- name: tc_007 :many
-- expect: NN ⊤
-- note: NOT NULL composite column, fields unknown
SELECT (s.r).a, ((s.r).a).zip FROM (SELECT t AS r FROM fz.t) s;

-- name: tc_008 :many
-- expect: NN NN
-- note: ROW cast
SELECT (s.c).street, (s.c).zip FROM (SELECT ROW('x', 1)::fz.addr AS c) s;

-- name: tc_009 :many
-- expect: NN NUL
-- note: nested ROW cast
SELECT ((s.c).home).zip, (s.c).tags FROM (SELECT ROW('n', ROW('s', 2)::fz.addr, NULL)::fz.person AS c) s;

-- name: tc_010 :many
-- expect: NN
-- note: implicit inner ROW
SELECT ((s.c).home).street FROM (SELECT ROW('n', ROW('s', 2), NULL)::fz.person AS c) s;

-- name: tc_011 :many
-- expect: NN
-- note: ROW tree through 2 levels
SELECT (((q.w).c).home).zip FROM (SELECT s AS w FROM (SELECT ROW('n', ROW('s', 2)::fz.addr, '{}')::fz.person AS c) s) q;

-- name: tc_012 :many
-- expect: NN ⊤
-- note: UNION ALL: meet of trees
SELECT (s.r).id, (s.r).x FROM (SELECT t AS r FROM fz.t UNION ALL SELECT t AS r FROM fz.t WHERE t.x IS NOT NULL) s;

-- name: tc_013 :many
-- expect: NN
-- note: UNION ALL: both proven
SELECT (s.r).x FROM (SELECT t AS r FROM fz.t WHERE t.x IS NOT NULL UNION ALL SELECT t AS r FROM fz.t WHERE t.x > 0) s;

-- name: tc_014 :many
-- expect: NN NN
-- note: CTE
WITH c AS (SELECT t AS r FROM fz.t WHERE t.x IS NOT NULL) SELECT (c.r).id, (c.r).x FROM c;

-- name: tc_015 :many
-- expect: NN ⊤
-- note: CTE twice
WITH c AS (SELECT t AS r FROM fz.t) SELECT (c1.r).id, (c2.r).x FROM c c1 JOIN c c2 ON (c1.r).id = (c2.r).id;

-- name: tc_016 :many
-- expect: NN ⊤ ⊤
-- note: view
SELECT (v.r).id, (v.r).x, v.x FROM fz.v;

-- name: tc_017 :many
-- expect: NN
-- note: view: top-level fact vs same field in tree
SELECT (v.r).x FROM fz.v WHERE v.x IS NOT NULL;

-- name: tc_018 :many
-- expect: NN
-- note: row IS NOT NULL in WHERE
SELECT (s.r).x FROM (SELECT t AS r FROM fz.t) s WHERE s.r IS NOT NULL;

-- name: tc_019 :many
-- expect: NN
-- note: parent WHERE on nested field
SELECT ((s.r).p).name FROM (SELECT t AS r FROM fz.t) s WHERE ((s.r).p).name IS NOT NULL;

-- name: tc_020 :many
-- expect: NN
-- note: inner WHERE on nested field
SELECT (s.c).street FROM (SELECT t.a AS c FROM fz.t WHERE (t.a).street IS NOT NULL) s;

-- name: tc_021 :many
-- expect: ⊤
-- note: deep path below unset field
SELECT (((s.r).p).home).zip FROM (SELECT t AS r FROM fz.t) s;

-- name: tc_022 :many
-- expect: NN
-- note: record = record never NULL
SELECT s.r = s.r FROM (SELECT t AS r FROM fz.t) s;

-- name: tc_023 :many
-- expect: NN NN
-- note: IS NULL results
SELECT s.r IS NULL, (s.r).p IS NOT NULL FROM (SELECT t AS r FROM fz.t) s;

-- name: tc_024 :many
-- expect: NN
-- note: LATERAL
SELECT (l.r).id FROM fz.t, LATERAL (SELECT t AS r) l;

-- name: tc_025 :many
-- expect: NN
-- note: array in tree
SELECT (s.c).tags FROM (SELECT ROW('n', NULL, ARRAY['a'])::fz.person AS c) s;

-- name: tc_026 :many
-- expect: ⊤
-- note: scalar subquery of rows
SELECT ((SELECT t FROM fz.t LIMIT 1)).id;

-- name: tc_027 :many
-- expect: ⊤
-- note: COALESCE of composites
SELECT (COALESCE((s.r).p, ROW('z', NULL, NULL)::fz.person)).name FROM (SELECT t AS r FROM fz.t) s;

-- name: tc_028 :many
-- expect: ⊤
-- note: UNION with NULL row
SELECT (s.r).id FROM (SELECT t AS r FROM fz.t UNION ALL SELECT NULL) s;

-- name: tc_029 :many
-- expect: ⊤
-- note: padding at parent
SELECT (s.r).id FROM fz.u LEFT JOIN (SELECT t AS r FROM fz.t) s ON u.id = (s.r).id;

-- name: tc_030 :many
-- expect: NN
-- note: padding at parent + IS NOT NULL
SELECT (s.r).id FROM fz.u LEFT JOIN (SELECT t AS r FROM fz.t) s ON u.id = (s.r).id WHERE s.r IS NOT NULL;

-- name: tc_031 :many
-- expect: ⊤
-- note: padding in the middle
SELECT ((q.w).r).id FROM (SELECT s AS w FROM fz.u LEFT JOIN (SELECT t AS r FROM fz.t) s ON u.id = (s.r).id) q;

-- name: tc_032 :many
-- expect: NN
-- note: padding in the middle + IS NOT NULL
SELECT ((q.w).r).id FROM (SELECT s AS w FROM fz.u LEFT JOIN (SELECT t AS r FROM fz.t) s ON u.id = (s.r).id) q WHERE q.w IS NOT NULL;

-- name: tc_033 :many
-- expect: NN
-- note: maybe-NULL composite field keeps its subtree
SELECT ((x.w).k5).id FROM (SELECT q AS w FROM (SELECT a3 AS k5 FROM fz.u a2 LEFT JOIN fz.u a3 ON a2.id = a3.y) q) x WHERE (x.w).k5 IS DISTINCT FROM NULL;

-- name: tc_034 :many
-- expect: NN
-- note: star on derived row
SELECT s.* FROM (SELECT t AS r FROM fz.t) s;

-- name: tc_035 :many
-- expect: NN ⊤ ⊤ NN ⊤
-- note: field star
SELECT (s.r).* FROM (SELECT t AS r FROM fz.t) s;

-- name: tc_036 :many
-- expect: NUL
-- note: row ctor = row ctor can be NULL
SELECT ROW(1, 2) = ROW(1, NULL);

-- name: tc_037 :many
-- expect: NN
-- note: composite = cast row
SELECT (s.r).a = ROW('s', 2)::fz.addr FROM (SELECT t AS r FROM fz.t) s;
