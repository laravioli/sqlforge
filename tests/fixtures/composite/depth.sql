-- composites inside composites

-- name: d01 :many
-- note: Nest
SELECT n FROM fz.nest n;

-- name: d02 :many
-- note: AuditUnchecked
SELECT n.a FROM fz.nest n;

-- name: d03 :many
-- note: AcctUnchecked
SELECT (n.a).r AS r FROM fz.nest n;

-- name: d04 :many
-- note: -
SELECT ((n.a).r).id AS id FROM fz.nest n;

-- name: d05 :many
-- note: -
SELECT (n.a).id AS id FROM fz.nest n;

-- name: d35 :many
-- note: list[AcctUnchecked]
SELECT (n.a).rs AS rs FROM fz.nest n;

-- name: d20 :many
-- note: list[AuditUnchecked]
SELECT array_agg(n.a) AS xs FROM fz.nest n;

-- name: d34 :many
-- note: list[AuditUnchecked]
SELECT ARRAY[n.a] AS xs FROM fz.nest n;

-- name: d33 :many
-- note: AuditUnchecked
SELECT (SELECT n.a) AS a FROM fz.nest n;

-- name: d25 :many
-- note: AuditUnchecked
SELECT coalesce(n.a, ROW(1, NULL, NULL)::fz.audit) AS a FROM fz.nest n;

-- name: d27 :many
-- note: Acct Nest
SELECT u, n FROM fz.acct u LEFT JOIN fz.nest n ON n.id = u.id;

-- name: d37 :many
-- note: AuditUnchecked
SELECT v.a FROM fz.v_nest v;

-- name: d38 :many
-- note: VNest+p
SELECT v FROM fz.v_nest v;

-- name: d06 :many
-- note: Pair
SELECT n.p FROM fz.nest n WHERE n.p IS NULL;

-- name: d07 :many
-- note: -
SELECT n.id FROM fz.nest n WHERE NOT (n.p IS NULL) AND NOT (n.p IS NOT NULL);

-- name: d28 :many
-- note: Pair
SELECT n.p FROM fz.nest n WHERE n.p IS DISTINCT FROM NULL;

-- name: d08 :many
-- note: AcctUnchecked
SELECT a.r FROM fz.audit a WHERE a.r IS NULL;

-- name: d09 :many
-- note: AcctUnchecked
SELECT a.r FROM fz.audit a WHERE NOT (a.r IS NOT NULL);

-- name: d29 :many
-- note: Acct+email+score
SELECT a.r FROM fz.audit a WHERE a.r IS NOT NULL;

-- name: d23 :many
-- note: AcctUnchecked+id
SELECT a.r FROM fz.audit a WHERE (a.r).id IS NOT NULL;

-- name: d22 :many
-- note: Acct+email+score
SELECT (a.rs)[1] AS r FROM fz.audit a WHERE (a.rs)[1] IS NOT NULL;

-- name: d24 :many
-- note: Nest
SELECT n FROM fz.nest n WHERE (n.a).id IS NULL;

-- name: d31 :many
-- note: Audit+r+rs
SELECT n.a FROM fz.nest n WHERE n.a IS NOT NULL;

-- name: d26 :many
-- note: AcctUnchecked
SELECT (n.a).r AS r FROM fz.nest n WHERE n.a IS NOT NULL;

-- name: d10 :many
-- note: Audit+r+rs
SELECT a FROM fz.audit a WHERE a IS NOT NULL;

-- name: d11 :many
-- note: *
SELECT a FROM fz.audit a WHERE a IS NULL;

-- name: d12 :many
-- note: *
SELECT s.a FROM (SELECT a FROM fz.audit a) s WHERE s.a IS NULL;

-- name: d13 :many
-- note: Pair
SELECT s.p FROM (SELECT ROW(NULL, NULL)::fz.pair AS p) s WHERE s.p IS NULL;

-- name: d14 :many
-- note: Audit+r
SELECT ROW(1, ROW(NULL, NULL, NULL, NULL)::fz.acct, NULL)::fz.audit AS a;

-- name: d15 :many
-- note: AuditUnchecked+r
SELECT ROW(NULL, ROW(1, 'x', NULL, NULL)::fz.acct, NULL)::fz.audit AS a;

-- name: d16 :many
-- note: Acct
SELECT (s.a).r AS r FROM (SELECT ROW(1, ROW(1, 'x', NULL, NULL)::fz.acct, NULL)::fz.audit AS a) s;

-- name: d32 :many
-- note: Audit
SELECT ROW(n.id, (n.a).r, NULL)::fz.audit AS a FROM fz.nest n;

-- name: d17 :many
-- note: Acct
SELECT x.u FROM (SELECT (SELECT u FROM fz.acct u LIMIT 1) AS u) x;

-- name: d18 :many
-- note: Acct
SELECT t.y FROM (SELECT s.x AS y FROM (SELECT u AS x FROM fz.acct u) s) t;

-- name: d19 :many
-- note: AcctUnchecked+name
SELECT t.y FROM (SELECT s.x AS y FROM (SELECT ROW(NULL, 'n', NULL, NULL)::fz.acct AS x) s) t;

-- name: d30 :many
-- note: AcctUnchecked
SELECT (SELECT x FROM fz.acct x LIMIT 1) AS v FROM (SELECT ROW(NULL, NULL, NULL, NULL)::fz.acct AS x) t;
