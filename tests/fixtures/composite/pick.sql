-- fields of a composite chosen by CASE / COALESCE

-- name: pick_000 :many
-- expect: ⊤
SELECT (CASE WHEN t.a > 0 THEN t.r ELSE NULL END).x FROM pz.t;

-- name: pick_001 :many
-- expect: ⊤
SELECT (CASE WHEN t.a IS NULL THEN ROW(1, 'k')::pz.pr ELSE t.r END).y FROM pz.t;

-- name: pick_002 :many
-- expect: ⊤
SELECT (CASE WHEN t.a > 0 THEN t.r WHEN t.a < 0 THEN ROW(NULL, NULL)::pz.pr ELSE '(5,q)' END).x FROM pz.t;

-- name: pick_003 :many
-- expect: ⊤ ⊤
SELECT (COALESCE(t.r, ROW(t.a, 'z')::pz.pr)).x, (COALESCE(t.r, ROW(t.a, 'z')::pz.pr)).y FROM pz.t;

-- name: pick_004 :many
-- expect: ⊤ ⊤
SELECT (COALESCE(NULL, t.r)).x, (COALESCE(t.r, t.rn)).y FROM pz.t;

-- name: pick_005 :many
-- expect: ⊤ NUL
-- note: NULLIF(t.r, t.r) is NULL: record_eq finds any r equal to itself
SELECT (NULLIF(t.r, ROW(1, 'a')::pz.pr)).x, (NULLIF(t.r, t.r)).y FROM pz.t;

-- name: pick_006 :many
-- expect: ⊤
SELECT ((SELECT u.r FROM pz.t u WHERE u.id = t.id)).x FROM pz.t;

-- name: pick_007 :many
-- expect: ⊤
SELECT ((SELECT u.r FROM pz.t u WHERE u.id = t.id AND (u.r).x IS NOT NULL)).x FROM pz.t;

-- name: pick_008 :many
-- expect: ⊤
SELECT ((SELECT CASE WHEN u.a > 0 THEN u.r END FROM pz.t u WHERE u.id = t.id)).y FROM pz.t;

-- name: pick_009 :many
-- expect: NN NN
SELECT s.v, (s.v).x FROM (SELECT CASE WHEN t.a > 0 THEN t.r END AS v FROM pz.t) s WHERE (s.v).x IS NOT NULL;

-- name: pick_010 :many
-- expect: ⊤
SELECT (s.v).y FROM (SELECT COALESCE(t.r, ROW(NULL, 'w')::pz.pr) AS v FROM pz.t) s WHERE (s.v).x IS NULL;

-- name: pick_011 :many
-- expect: NUL
SELECT CASE WHEN (CASE WHEN t.a > 0 THEN t.r END) IS NULL AND NOT ((CASE WHEN t.a > 0 THEN t.r END) IS NULL) THEN 1 END FROM pz.t;

-- name: pick_012 :many
-- expect: NN
SELECT (CASE WHEN (t.r).x IS NOT NULL THEN t.r ELSE t.rn END).x FROM pz.t WHERE (t.rn).x IS NOT NULL;

-- name: pick_013 :many
-- expect: ⊤
-- note: t.r IS NULL holds on ROW(NULL, NULL), which COALESCE keeps
SELECT (COALESCE(t.r, t.rn)).x FROM pz.t WHERE (t.rn).x IS NOT NULL AND ((t.r).x IS NOT NULL OR t.r IS NULL);

-- name: pick_014 :many
-- expect: ⊤
-- witness: INSERT INTO pz.t (id, c, s2, g, rn, r) VALUES (1, 1, 'x', true, ROW(1, 'a'), ROW(1, 'a'))
-- note: NULLIF gives NULL when t.rn equals t.r
SELECT (NULLIF(t.rn, t.r)).x FROM pz.t WHERE (t.rn).x IS NOT NULL;

-- name: pick_015 :many
-- expect: ⊤
SELECT ((SELECT u.rn FROM pz.t u WHERE u.id = t.id AND (u.rn).y IS NOT NULL)).y FROM pz.t;
