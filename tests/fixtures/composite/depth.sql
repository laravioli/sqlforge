-- composites inside composites

-- name: d01 :many
-- expect: NN@fz.nest
-- note: Nest
SELECT n FROM fz.nest n;

-- name: d02 :many
-- expect: ⊤
-- note: AuditUnchecked
SELECT n.a FROM fz.nest n;

-- name: d03 :many
-- expect: ⊤
-- note: AcctUnchecked
SELECT (n.a).r AS r FROM fz.nest n;

-- name: d04 :many
-- expect: ⊤
-- note: -
SELECT ((n.a).r).id AS id FROM fz.nest n;

-- name: d05 :many
-- expect: ⊤
-- note: -
SELECT (n.a).id AS id FROM fz.nest n;

-- name: d35 :many
-- expect: ⊤[⊤]
-- note: list[AcctUnchecked]
SELECT (n.a).rs AS rs FROM fz.nest n;

-- name: d20 :many
-- expect: ⊤[⊤]
-- note: list[AuditUnchecked]
SELECT array_agg(n.a) AS xs FROM fz.nest n;

-- name: d34 :many
-- expect: NN[⊤]
-- note: list[AuditUnchecked]
SELECT ARRAY[n.a] AS xs FROM fz.nest n;

-- name: d33 :many
-- expect: ⊤
-- note: AuditUnchecked
SELECT (SELECT n.a) AS a FROM fz.nest n;

-- name: d25 :many
-- expect: NN
-- note: n.a is a stored value, not a row of fz.audit: no table claimed
-- note: AuditUnchecked
SELECT coalesce(n.a, ROW(1, NULL, NULL)::fz.audit) AS a FROM fz.nest n;

-- name: d27 :many
-- expect: NN@fz.acct ⊤@fz.nest
-- note: Acct Nest
SELECT u, n FROM fz.acct u LEFT JOIN fz.nest n ON n.id = u.id;

-- name: d37 :many
-- expect: ⊤
-- note: AuditUnchecked
SELECT v.a FROM fz.v_nest v;

-- name: d38 :many
-- expect: NN@fz.v_nest
-- note: VNest+p
SELECT v FROM fz.v_nest v;

-- name: d06 :many
-- expect: NN
-- note: n.p is NOT NULL: n.p IS NULL keeps ROW(NULL, NULL), a value
-- note: Pair
SELECT n.p FROM fz.nest n WHERE n.p IS NULL;

-- name: d07 :many
-- expect: NN
-- note: -
SELECT n.id FROM fz.nest n WHERE NOT (n.p IS NULL) AND NOT (n.p IS NOT NULL);

-- name: d28 :many
-- expect: NN
-- note: Pair
SELECT n.p FROM fz.nest n WHERE n.p IS DISTINCT FROM NULL;

-- name: d08 :many
-- expect: ⊤
-- witness: INSERT INTO fz.audit (id, r) VALUES (1, ROW(NULL, NULL, NULL, NULL))
-- note: a stored fz.acct value may be ROW(NULL, NULL, NULL, NULL), which IS NULL
-- note: AcctUnchecked
SELECT a.r FROM fz.audit a WHERE a.r IS NULL;

-- name: d09 :many
-- expect: ⊤
-- note: AcctUnchecked
SELECT a.r FROM fz.audit a WHERE NOT (a.r IS NOT NULL);

-- name: d29 :many
-- expect: NN@fz.acct
-- note: IS NOT NULL: every field is not NULL, id and name too
-- note: Acct+email+score
SELECT a.r FROM fz.audit a WHERE a.r IS NOT NULL;

-- name: d23 :many
-- expect: NN
-- note: AcctUnchecked+id
SELECT a.r FROM fz.audit a WHERE (a.r).id IS NOT NULL;

-- name: d22 :many
-- expect: NN@fz.acct
-- note: IS NOT NULL: every field is not NULL, id and name too
-- note: Acct+email+score
SELECT (a.rs)[1] AS r FROM fz.audit a WHERE (a.rs)[1] IS NOT NULL;

-- name: d24 :many
-- expect: NN@fz.nest
-- note: Nest
SELECT n FROM fz.nest n WHERE (n.a).id IS NULL;

-- name: d31 :many
-- expect: NN@fz.audit
-- note: IS NOT NULL: every field is not NULL, id too
-- note: Audit+r+rs
SELECT n.a FROM fz.nest n WHERE n.a IS NOT NULL;

-- name: d26 :many
-- expect: NN
-- note: IS NOT NULL is not recursive: r is not NULL, its fields may be
-- note: AcctUnchecked
SELECT (n.a).r AS r FROM fz.nest n WHERE n.a IS NOT NULL;

-- name: d10 :many
-- expect: NN@fz.audit
-- note: Audit+r+rs
SELECT a FROM fz.audit a WHERE a IS NOT NULL;

-- name: d11 :many
-- expect: ⊥
-- note: a IS NULL needs every field NULL, and a.id is NOT NULL
-- note: *
SELECT a FROM fz.audit a WHERE a IS NULL;

-- name: d12 :many
-- expect: ⊥
-- note: a IS NULL needs every field NULL, and a.id is NOT NULL
-- note: *
SELECT s.a FROM (SELECT a FROM fz.audit a) s WHERE s.a IS NULL;

-- name: d13 :many
-- expect: NN
-- note: Pair
SELECT s.p FROM (SELECT ROW(NULL, NULL)::fz.pair AS p) s WHERE s.p IS NULL;

-- name: d14 :many
-- expect: NN@fz.audit
-- note: its NOT NULL column id is 1
-- note: Audit+r
SELECT ROW(1, ROW(NULL, NULL, NULL, NULL)::fz.acct, NULL)::fz.audit AS a;

-- name: d15 :many
-- expect: NN
-- note: its id is NULL: no row of fz.audit
-- note: AuditUnchecked+r
SELECT ROW(NULL, ROW(1, 'x', NULL, NULL)::fz.acct, NULL)::fz.audit AS a;

-- name: d16 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT (s.a).r AS r FROM (SELECT ROW(1, ROW(1, 'x', NULL, NULL)::fz.acct, NULL)::fz.audit AS a) s;

-- name: d32 :many
-- expect: NN@fz.audit
-- note: Audit
SELECT ROW(n.id, (n.a).r, NULL)::fz.audit AS a FROM fz.nest n;

-- name: d17 :many
-- expect: ⊤@fz.acct
-- note: Acct
SELECT x.u FROM (SELECT (SELECT u FROM fz.acct u LIMIT 1) AS u) x;

-- name: d18 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT t.y FROM (SELECT s.x AS y FROM (SELECT u AS x FROM fz.acct u) s) t;

-- name: d19 :many
-- expect: NN
-- note: its id is NULL: no row of fz.acct
-- note: AcctUnchecked+name
SELECT t.y FROM (SELECT s.x AS y FROM (SELECT ROW(NULL, 'n', NULL, NULL)::fz.acct AS x) s) t;

-- name: d30 :many
-- expect: ⊤
-- note: x is the outer column t.x: a column name of any level comes before a whole-row reference to the alias x
-- note: AcctUnchecked
SELECT (SELECT x FROM fz.acct x LIMIT 1) AS v FROM (SELECT ROW(NULL, NULL, NULL, NULL)::fz.acct AS x) t;
