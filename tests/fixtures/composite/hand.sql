-- rows of tables: stored, built, nested, filtered

-- name: q01 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u;

-- name: q02 :many
-- expect: NN@fz.acct
-- params: 1
-- note: Acct
SELECT u FROM fz.acct u WHERE u.id = :p1;

-- name: q03 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT u FROM fz.acct u WHERE u.email IS NOT NULL;

-- name: q04 :many
-- expect: NN@fz.acct
-- note: Acct+email+score
SELECT u FROM fz.acct u WHERE u.email IS NOT NULL AND u.score IS NOT NULL;

-- name: q05 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u WHERE u.email IS NULL;

-- name: q06 :many
-- expect: NN@fz.acct
-- witness: INSERT INTO fz.acct VALUES (1, 'n', 'b@x', 1)
-- note: Acct+email
SELECT u FROM fz.acct u WHERE u.email = 'b@x';

-- name: q07 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT u FROM fz.acct u WHERE u.email LIKE 'b%';

-- name: q08 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT u FROM fz.acct u WHERE coalesce(u.email, '') <> '';

-- name: q09 :many
-- expect: NN@fz.acct
-- note: Acct+email+score
SELECT u FROM fz.acct u WHERE u IS NOT NULL;

-- name: q10 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u WHERE NOT (u IS NULL);

-- name: q11 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u WHERE u.score > 3 OR u.email IS NOT NULL;

-- name: q12 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u ORDER BY u.name LIMIT 5;

-- name: q13 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT DISTINCT u FROM fz.acct u JOIN fz.orders o ON o.acct_id = u.id;

-- name: q81 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u WHERE u.email IS NOT NULL OR u.score IS NOT NULL;

-- name: q82 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT u FROM fz.acct u WHERE (u.email IS NOT NULL) = true;

-- name: q84 :many
-- expect: NN@fz.orders
-- note: Orders+acct_id
SELECT o FROM fz.orders o WHERE o.acct_id IN (1, 2);

-- name: q85 :many
-- expect: NN@fz.orders
-- note: Orders+acct_id
SELECT o FROM fz.orders o WHERE o.acct_id BETWEEN 1 AND 5;

-- name: q86 :many
-- expect: NN@fz.orders
-- note: Orders+acct_id
SELECT o FROM fz.orders o WHERE o.acct_id IS DISTINCT FROM NULL;

-- name: q87 :many
-- expect: NN@fz.orders
-- note: Orders+acct_id
SELECT o FROM fz.orders o WHERE NOT (o.acct_id IS NULL);

-- name: q88 :many
-- expect: ⊥
-- note: *
SELECT u FROM fz.acct u WHERE u.email IS NOT NULL AND u.email IS NULL;

-- name: q14 :many
-- expect: NN@fz.acct NN@fz.orders
-- note: Acct Orders+acct_id
SELECT u, o FROM fz.acct u JOIN fz.orders o ON o.acct_id = u.id;

-- name: q15 :many
-- expect: NN@fz.acct ⊤@fz.orders
-- note: Acct Orders+acct_id
SELECT u, o FROM fz.acct u LEFT JOIN fz.orders o ON o.acct_id = u.id;

-- name: q16 :many
-- expect: NN@fz.orders ⊤@fz.acct
-- note: Orders Acct
SELECT o, u FROM fz.orders o LEFT JOIN fz.acct u ON u.id = o.acct_id;

-- name: q17 :many
-- expect: ⊤@fz.acct ⊤@fz.orders
-- note: Acct Orders
SELECT u, o FROM fz.acct u FULL JOIN fz.orders o ON o.acct_id = u.id;

-- name: q18 :many
-- expect: ⊤@fz.orders NN@fz.acct
-- note: Orders+acct_id Acct
SELECT o, u FROM fz.orders o RIGHT JOIN fz.acct u ON u.id = o.acct_id;

-- name: q19 :many
-- expect: NN@fz.acct NN@fz.tag
-- note: Acct Tag
SELECT u, t FROM fz.acct u CROSS JOIN fz.tag t;

-- name: q20 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u JOIN fz.orders o USING (id);

-- name: q21 :many
-- expect: NN@fz.acct ⊤@fz.acct
-- note: Acct Acct
SELECT u1, u2 FROM fz.acct u1 LEFT JOIN fz.acct u2 ON u2.id = u1.id + 1;

-- name: q22 :many
-- expect: NN@fz.acct ⊤@fz.orders
-- note: Acct Orders+acct_id+note
SELECT u, o FROM fz.acct u LEFT JOIN fz.orders o ON o.acct_id = u.id AND o.note IS NOT NULL;

-- name: q23 :many
-- expect: NN@fz.orders
-- note: Orders+acct_id
SELECT o FROM fz.orders o JOIN fz.acct u ON u.id = o.acct_id WHERE u.email IS NOT NULL;

-- name: q83 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u JOIN fz.orders o ON o.acct_id = u.id WHERE o.note IS NOT NULL;

-- name: q74 :many
-- expect: NN@fz.acct NN
-- note: Acct -
SELECT u, count(*) AS n FROM fz.acct u JOIN fz.orders o ON o.acct_id = u.id GROUP BY u;

-- name: q75 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u WHERE EXISTS (SELECT 1 FROM fz.orders o WHERE o.acct_id = u.id);

-- name: q76 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u WHERE u.id IN (SELECT acct_id FROM fz.orders);

-- name: q24 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT s.u FROM (SELECT u FROM fz.acct u) s;

-- name: q25 :many
-- expect: NN@fz.acct
-- note: Acct+score
SELECT s.u FROM (SELECT u FROM fz.acct u WHERE u.score IS NOT NULL) s;

-- name: q26 :many
-- expect: NN@fz.acct
-- note: Acct
WITH x AS (SELECT u FROM fz.acct u) SELECT x.u FROM x;

-- name: q27 :many
-- expect: NN@fz.acct ⊤@fz.orders
-- note: Acct+email Orders+acct_id
WITH x AS (SELECT u FROM fz.acct u WHERE u.email IS NOT NULL) SELECT x.u, o FROM x LEFT JOIN fz.orders o ON o.acct_id = (x.u).id;

-- name: q28 :many
-- expect: ⊤@fz.acct
-- note: Acct
SELECT (SELECT u FROM fz.acct u WHERE u.id = o.acct_id) AS u FROM fz.orders o;

-- name: q29 :many
-- expect: NN@fz.acct ⊤@fz.orders
-- note: Acct Orders+acct_id
SELECT u, l.o FROM fz.acct u LEFT JOIN LATERAL (SELECT o FROM fz.orders o WHERE o.acct_id = u.id LIMIT 1) l ON true;

-- name: q30 :many
-- expect: NN@fz.acct
-- note: Acct+email+score
SELECT s.u FROM (SELECT u FROM fz.acct u) s WHERE s.u IS NOT NULL;

-- name: q31 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT s.u FROM (SELECT u FROM fz.acct u UNION ALL SELECT u FROM fz.acct u WHERE u.id = 1) s;

-- name: q32 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u UNION ALL SELECT u FROM fz.acct u WHERE u.email IS NOT NULL;

-- name: q33 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT u FROM fz.acct u WHERE u.email IS NOT NULL UNION SELECT u FROM fz.acct u WHERE u.email IS NOT NULL AND u.score > 0;

-- name: q34 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u UNION SELECT ROW(9, 'z', NULL, NULL)::fz.acct;

-- name: q35 :many
-- expect: NN
-- note: ROW(NULL, 'z', NULL, NULL) is no row of fz.acct (id is NOT NULL)
-- note: AcctUnchecked+name
SELECT u FROM fz.acct u UNION ALL SELECT ROW(NULL, 'z', NULL, NULL)::fz.acct;

-- name: q36 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u INTERSECT SELECT u FROM fz.acct u WHERE u.id > 1;

-- name: q37 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT u FROM fz.acct u WHERE u.email IS NOT NULL EXCEPT SELECT u FROM fz.acct u WHERE u.id = 1;

-- name: q38 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT ROW(1, 'x', NULL, NULL)::fz.acct AS r;

-- name: q39 :many
-- expect: NN@fz.acct
-- note: Acct+email+score
SELECT ROW(1, 'x', 'e', 2)::fz.acct AS r;

-- name: q40 :many
-- expect: NN
-- note: its id is NULL: no row of fz.acct
-- note: AcctUnchecked+name
SELECT ROW(NULL, 'x', NULL, NULL)::fz.acct AS r;

-- name: q41 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT ROW(u.id, u.name, u.email, u.score)::fz.acct AS r FROM fz.acct u;

-- name: q42 :many
-- expect: NN
-- note: o.acct_id may be NULL: no row of fz.acct then
-- note: AcctUnchecked+name
SELECT ROW(o.acct_id, 'n', NULL, NULL)::fz.acct AS r FROM fz.orders o;

-- name: q43 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT ROW(o.acct_id, 'n', NULL, NULL)::fz.acct AS r FROM fz.orders o WHERE o.acct_id IS NOT NULL;

-- name: q44 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT ROW(coalesce(o.acct_id, 0), 'n', o.note, NULL)::fz.acct AS r FROM fz.orders o;

-- name: q45 :many
-- expect: NN
-- note: its name is NULL: no row of fz.acct
-- note: AcctUnchecked+id
SELECT ROW(u.id, NULL, NULL, NULL)::fz.acct AS r FROM fz.acct u;

-- name: q46 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT CAST(ROW(1, 'x', NULL, NULL) AS fz.acct) AS r;

-- name: q79 :many
-- expect: NN
-- note: Pair+x
SELECT ROW(1, NULL)::fz.pair AS p;

-- name: q80 :many
-- expect: NN
-- note: Pair+x+y
SELECT ROW(1, 'y')::fz.pair AS p;

-- name: q47 :many
-- expect: ⊤
-- witness:
-- witness_params: NULL
-- note: NULL when :p1 is NULL; fields missing from the JSON are NULL
-- params: '{"name": "x"}'
-- note: AcctUnchecked
SELECT jsonb_populate_record(NULL::fz.acct, :p1) AS r;

-- name: q48 :many
-- expect: NN
-- note: fz.mk_acct() returns a row whose fields are all NULL: a value, no row of fz.acct
-- note: AcctUnchecked
SELECT fz.mk_acct() AS r;

-- name: q49 :many
-- expect: NN
-- note: fz.acct_set() adds a row whose id is NULL: no row of fz.acct
-- note: AcctUnchecked
SELECT x FROM fz.acct_set() x;

-- name: q50 :many
-- expect: ⊤
-- note: AcctUnchecked
SELECT a.r FROM fz.audit a;

-- name: q51 :many
-- expect: NN@fz.audit
-- note: Audit
SELECT a FROM fz.audit a;

-- name: q52 :many
-- expect: ⊤
-- note: AcctUnchecked
SELECT (a.rs)[1] AS r FROM fz.audit a;

-- name: q53 :many
-- expect: ⊤[⊤]
-- note: list[AcctUnchecked]
SELECT a.rs FROM fz.audit a;

-- name: q54 :many
-- expect: ⊤[NN@fz.acct]
-- note: list[Acct]
SELECT array_agg(u) AS us FROM fz.acct u;

-- name: q55 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT coalesce(u2, u1) AS u FROM fz.acct u1 LEFT JOIN fz.acct u2 ON u2.id = u1.id + 1;

-- name: q56 :many
-- expect: ⊤@fz.acct
-- witness: INSERT INTO fz.acct VALUES (1, 'n', NULL, 5)
-- note: Acct
SELECT CASE WHEN u.score > 3 THEN u END AS u FROM fz.acct u;

-- name: q57 :many
-- expect: NN@fz.acct
-- note: Dacct+id+name
SELECT ROW(1, 'a', NULL, NULL)::fz.dacct AS d;

-- name: q58 :many
-- expect: NN@fz.pa
-- note: Pa
SELECT p FROM fz.pa p;

-- name: q59 :many
-- expect: NN
-- note: the child fz.chi does not inherit a's NOT NULL (NO INHERIT): its rows may hold a NULL a
-- requires: pg18
-- note: Par
SELECT p FROM fz.par p;

-- name: q60 :many
-- expect: NN@fz.par
-- requires: pg18
-- note: Par+a
SELECT p FROM fz.par p WHERE p.a IS NOT NULL;

-- name: q61 :many
-- expect: NN
-- note: a's NOT NULL is NOT VALID: a row stored before it holds a NULL a
-- requires: pg18
-- note: Nv
SELECT n FROM fz.nv n;

-- name: q62 :many
-- expect: NN@fz.chi
-- requires: pg18
-- note: Chi
SELECT c FROM fz.chi c;

-- name: q63 :many
-- expect: NN@fz.ft
-- note: a foreign table's NOT NULL is assumed
-- requires: fdw
-- note: Ft
SELECT f FROM fz.ft f;

-- name: q138 :many
-- expect: NN@fz.ft_raw
-- requires: fdw
-- note: FtRaw
SELECT f FROM fz.ft_raw f;

-- name: q139 :many
-- expect: ⊥
-- note: a foreign table's NOT NULL is assumed
-- requires: fdw
-- note: -
SELECT f.id FROM fz.ft f WHERE f.id IS NULL;

-- name: q140 :many
-- expect: NN@fz.acct ⊤@fz.ft
-- requires: fdw
-- note: Acct Ft
SELECT u, f FROM fz.acct u LEFT JOIN fz.ft f ON f.id = u.id;

-- name: q141 :many
-- expect: NN@fz.ft_raw
-- requires: fdw
-- note: FtRaw+id
SELECT f FROM fz.ft_raw f WHERE f.id IS NOT NULL;

-- name: q64 :many
-- expect: NN@fz.v_acct
-- note: VAcct+id+name
SELECT v FROM fz.v_acct v;

-- name: q65 :many
-- expect: NN@fz.tag
-- note: Tag
SELECT t FROM fz.tag t;

-- name: q66 :many
-- expect: NN@fz.tag
-- note: Tag+id
SELECT t FROM fz.tag t WHERE t.id IS NOT NULL;

-- name: q67 :many
-- expect: NN@fz.weird
-- note: Weird
SELECT w FROM fz.weird w;

-- name: q68 :many
-- expect: NN@fz.weird
-- note: Weird
SELECT w FROM fz.weird w WHERE w.note IS NOT NULL;

-- name: q69 :many
-- expect: NN
-- note: "my col" is NULL: no row of fz.weird
-- note: WeirdUnchecked
SELECT ROW(NULL, 'x')::fz.weird AS w;

-- name: q70 :many
-- expect: NN@fz.par
-- note: ONLY: the parent's own rows, where a's NOT NULL holds
-- requires: pg18
-- note: Par+a
SELECT p FROM ONLY fz.par p;

-- name: q71 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u TABLESAMPLE SYSTEM (100);

-- name: q72 :many
-- expect: NN NN@fz.acct
-- note: - Acct
SELECT u.id, u FROM fz.acct u;

-- name: q73 :many
-- expect: NN NN@fz.acct
-- note: - Acct
SELECT (u).name AS n, u FROM fz.acct u;

-- name: q77 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u WHERE u.id = 1 FOR UPDATE;

-- name: q78 :many
-- expect: NN@fz.acct
-- params: 1, 'a'
-- note: Acct
SELECT u FROM fz.acct u WHERE u.id = :p1 AND u.name = :p2;

-- name: q89 :many
-- expect: ⊤@fz.acct
-- note: Acct+email
SELECT (SELECT u FROM fz.acct u WHERE u.email IS NOT NULL LIMIT 1) AS u;

-- name: q90 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT t.u FROM (SELECT s.u FROM (SELECT u FROM fz.acct u WHERE u.email IS NOT NULL) s) t;

-- name: q91 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT u FROM fz.acct u WHERE u.email IS NOT NULL AND u.score IS NULL;

-- name: q92 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT u FROM fz.acct u LEFT JOIN fz.orders o ON o.acct_id = u.id WHERE o.id IS NULL;

-- name: q93 :many
-- expect: NN@fz.orders
-- note: Orders+acct_id
SELECT o FROM fz.acct u LEFT JOIN fz.orders o ON o.acct_id = u.id WHERE o.id IS NOT NULL;

-- name: q94 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT u FROM fz.acct u WHERE u.email IS NOT NULL UNION ALL SELECT ROW(5, 'e', 'e@x', NULL)::fz.acct;

-- name: q95 :many
-- expect: NN@fz.acct NN@fz.acct
-- note: Acct+score Acct+score
WITH x AS (SELECT u FROM fz.acct u WHERE u.score IS NOT NULL) SELECT a.u, b.u AS u2 FROM x a JOIN x b ON (a.u).id = (b.u).id;

-- name: q96 :many
-- expect: NN
-- note: o.acct_id may be NULL: no row of fz.acct then
-- note: AcctUnchecked+name
SELECT x.r FROM (SELECT ROW(o.acct_id, 'n', NULL, NULL)::fz.acct AS r FROM fz.orders o) x;

-- name: q97 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT x.r FROM (SELECT ROW(o.acct_id, 'n', NULL, NULL)::fz.acct AS r FROM fz.orders o) x WHERE (x.r).id IS NOT NULL;

-- name: q98 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT s.u FROM (SELECT u, u.email AS e FROM fz.acct u) s WHERE s.e IS NOT NULL;

-- name: q99 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT v.column1 AS r FROM (VALUES (ROW(1, 'x', NULL, NULL)::fz.acct)) v;

-- name: q100 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT ROW(u.id, u.name, u.email, u.score)::fz.acct AS r FROM fz.acct u WHERE u.email IS NOT NULL;

-- name: q101 :many
-- expect: NN
-- note: -
WITH x AS (SELECT id, name FROM fz.acct) SELECT x FROM x;

-- name: q102 :many
-- expect: NN@fz.acct ⊤@fz.orders
-- note: Acct Orders+acct_id
SELECT u, o FROM fz.acct u LEFT JOIN fz.orders o ON o.acct_id = u.id WHERE o.note IS NULL;

-- name: q104 :many
-- expect: NN@fz.acct
-- witness: INSERT INTO fz.acct VALUES (1, 'n', 'b@x', 5)
-- note: Acct+email+score
SELECT u FROM fz.acct u WHERE (u.email, u.score) = ('b@x', 5);

-- name: q105 :many
-- expect: NN@fz.acct
-- witness: INSERT INTO fz.acct VALUES (1, 'n', 'b@x', 1)
-- params: '{b@x}'
-- note: Acct+email
SELECT u FROM fz.acct u WHERE u.email = ANY(:p1);

-- name: q106 :many
-- expect: NN@fz.acct NN
-- note: Acct -
SELECT u, row_number() OVER (ORDER BY u.id) AS n FROM fz.acct u;

-- name: q107 :many
-- expect: NN@fz.acct
-- params: 0, 10
-- note: Acct
SELECT u FROM fz.acct u WHERE u.id > :p1 ORDER BY u.id LIMIT :p2;

-- name: q108 :many
-- expect: NN@fz.acct NN@fz.orders
-- note: Acct Orders+acct_id
SELECT u, l.o FROM fz.acct u JOIN LATERAL (SELECT o FROM fz.orders o WHERE o.acct_id = u.id ORDER BY o.id DESC LIMIT 1) l ON true;

-- name: q109 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT u FROM fz.acct u WHERE u.email IS NOT NULL AND u.id IN (SELECT o.acct_id FROM fz.orders o WHERE o.note IS NOT NULL);

-- name: q112 :many
-- expect: NN@fz.acct
-- params: NULL
-- note: Acct
SELECT u FROM fz.acct u WHERE (:p1::text IS NULL OR u.email = :p1);

-- name: q114 :many
-- expect: NN@fz.audit
-- note: Audit+r
SELECT a FROM fz.audit a JOIN fz.acct u ON (a.r).id = u.id;

-- name: q115 :many
-- expect: NN
-- note: a stored value: its name may be NULL
-- note: AcctUnchecked+id
SELECT a.r FROM fz.audit a WHERE (a.r).id IS NOT NULL;

-- name: q116 :many
-- expect: NN
-- note: -
SELECT ROW(u.id, u.name) AS r FROM fz.acct u;

-- name: q117 :many
-- expect: NUL
-- note: *
SELECT NULL::fz.acct AS u;

-- name: q118 :many
-- expect: NN@fz.acct NN[NN@fz.orders]
-- note: Acct list[Orders+acct_id]
SELECT u, array_agg(o ORDER BY o.id) AS os FROM fz.acct u JOIN fz.orders o ON o.acct_id = u.id GROUP BY u;

-- name: q119 :many
-- expect: NN@fz.acct NN[NN@fz.orders]
-- note: Acct list[Orders+acct_id]
SELECT u, ARRAY(SELECT o FROM fz.orders o WHERE o.acct_id = u.id ORDER BY o.id) AS os FROM fz.acct u;

-- name: q120 :many
-- expect: ⊤[NN@fz.orders]
-- note: list[Orders+note]
SELECT array_agg(o) FILTER (WHERE o.note IS NOT NULL) AS os FROM fz.orders o;

-- name: q121 :many
-- expect: NN[NN@fz.orders]
-- note: list[Orders+acct_id]
SELECT coalesce(array_agg(o ORDER BY o.id) FILTER (WHERE o.id IS NOT NULL), '{}') AS os FROM fz.acct u LEFT JOIN fz.orders o ON o.acct_id = u.id GROUP BY u;

-- name: q122 :many
-- expect: ⊤[NN@fz.orders]
-- note: list[Orders+acct_id]
SELECT l.os FROM fz.acct u LEFT JOIN LATERAL (SELECT array_agg(o) AS os FROM fz.orders o WHERE o.acct_id = u.id) l ON true;

-- name: q123 :many
-- expect: ⊤[NN@fz.orders]
-- note: list[Orders+acct_id]
SELECT (SELECT array_agg(o) FROM fz.orders o WHERE o.acct_id = u.id) AS os FROM fz.acct u;

-- name: q124 :many
-- expect: ⊤[NN]
-- note: o.acct_id may be NULL: no row of fz.acct then
-- note: list[AcctUnchecked+name]
SELECT array_agg(ROW(o.acct_id, 'n', NULL, NULL)::fz.acct) AS rs FROM fz.orders o;

-- name: q125 :many
-- expect: NN[NN@fz.acct]
-- note: list[Acct]
SELECT ARRAY[ROW(1, 'x', NULL, NULL)::fz.acct] AS rs;

-- name: q126 :many
-- expect: NN@fz.acct NN[⊤@fz.orders] NN[NN@fz.tag]
-- note: Acct list[Orders+acct_id] list[Tag]
SELECT u, array_agg(DISTINCT o) AS os, array_agg(DISTINCT t) AS ts FROM fz.acct u LEFT JOIN fz.orders o ON o.acct_id = u.id CROSS JOIN fz.tag t GROUP BY u;

-- name: q128 :many
-- expect: ⊤@fz.acct
-- note: Acct
SELECT (array_agg(u))[1] AS u FROM fz.acct u;

-- name: q129 :many
-- expect: ⊤[NN@fz.acct]
-- note: list[Acct+email]
SELECT array_agg(u) AS us FROM fz.acct u WHERE u.email IS NOT NULL;

-- name: q130 :many
-- expect: NN@fz.acct NN[⊤@fz.orders]
-- note: Acct list[Orders+acct_id]
SELECT u, array_agg(o) AS os FROM fz.acct u LEFT JOIN fz.orders o ON o.acct_id = u.id GROUP BY u;

-- name: q131 :many
-- expect: NN@fz.acct ⊤[NN@fz.orders]
-- note: Acct list[Orders+acct_id]
WITH x AS (SELECT o.acct_id, array_agg(o) AS os FROM fz.orders o GROUP BY o.acct_id) SELECT u, x.os FROM fz.acct u LEFT JOIN x ON x.acct_id = u.id;

-- name: q132 :many
-- expect: ⊤[⊤]
-- note: list[AcctUnchecked]
SELECT array_agg(a.r) AS rs FROM fz.audit a;

-- name: q133 :many
-- expect: NN@fz.acct NN[NN]
-- note: fz.acct_set() adds a row whose id is NULL: no row of fz.acct
-- note: Acct list[AcctUnchecked]
SELECT u, ARRAY(SELECT x FROM fz.acct_set() x) AS xs FROM fz.acct u;

-- name: q134 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT v.u FROM fz.v_wr v;

-- name: q135 :many
-- expect: NN@fz.acct
-- note: Acct+email
SELECT v.r FROM fz.v_row v;

-- name: q136 :many
-- expect: NN@fz.acct NN
-- note: Acct+email -
SELECT v.r, v.uid FROM fz.v_row v WHERE v.uid > 1;

-- name: q137 :many
-- expect: NN@fz.v_wr
-- note: VWr+u+uid
SELECT v FROM fz.v_wr v;

-- name: q142 :many
-- expect: NN ⊤@fz.acct NN@fz.acct
-- note: - Acct+score Acct
SELECT * FROM fz.v_case;

-- name: q143 :many
-- expect: ⊤ NN[NN@fz.orders] NN@fz.orders
-- note: - list[Orders] Orders
SELECT * FROM fz.v_agg;

-- name: q144 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT * FROM fz.v_sub;

-- name: q145 :many
-- expect: NN@fz.audit NN[NN@fz.acct] NN
-- note: Audit+r+rs list[Acct] -
SELECT * FROM fz.v_rowc;

-- name: q146 :many
-- expect: ⊤@fz.acct
-- note: Acct
SELECT (array_agg(u ORDER BY u.id DESC))[1] AS u FROM fz.acct u;

-- name: q147 :many
-- expect: NN[NN@fz.acct] NN@fz.acct NN@fz.acct
-- note: list[Acct] Acct Acct
SELECT ARRAY[u] AS a, u::text::fz.acct AS rt, ROW(u.*)::fz.acct AS b FROM fz.acct u;

-- name: q148 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT x.u FROM fz.acct u, LATERAL (SELECT u.*::fz.acct AS u) x;

-- name: q149 :many
-- expect: NN NN
-- note: - -
SELECT to_jsonb(u.*) AS j, u.id FROM fz.acct u;

-- name: q150 :many
-- expect: NN@fz.acct NN
-- note: Acct+email -
SELECT v.u, v.uid FROM fz.v_wr v WHERE v.uid > 1;

-- name: q151 :many
-- expect: NN@fz.acct
-- note: Acct
SELECT s.u FROM fz.v_sub s;
