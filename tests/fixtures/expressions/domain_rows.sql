-- a domain over a row type and its base are rows of one shape: PostgreSQL reads the domain
-- with its base's layout (typcache.c, lookup_rowtype_tupdesc_domain). A value of the domain
-- cast to the base keeps its fields beside a row of the base (findings H.66, H.69 3)
-- search_path: domain_rows

-- name: case_relabel_field :many
-- expect: NN
-- note: rd::pr relabels rd to its base, a row of the same shape as ROW(1, 'a')::pr: x is NOT NULL on the first arm by the WHERE, 1 on the second
-- witness: INSERT INTO t (id, rd) VALUES (1, ROW(1, 'a')), (2, ROW(NULL, 'b'))
SELECT (CASE WHEN t.id > 0 THEN t.rd::pr ELSE ROW(1, 'a')::pr END).x FROM t WHERE (t.rd).x IS NOT NULL;

-- name: union_relabel_field :many
-- expect: NN
-- note: the same through a UNION ALL's arms
-- witness: INSERT INTO t (id, rd) VALUES (1, ROW(1, 'a')), (2, ROW(NULL, 'b'))
SELECT (u.v).x FROM (SELECT t.rd::pr AS v FROM t WHERE (t.rd).x IS NOT NULL UNION ALL SELECT ROW(1, 'a')::pr) u;

-- name: case_coerce_field :many
-- expect: NN
-- note: both arms cast to the domain (CoerceToDomain), x NOT NULL on the first by the WHERE
-- witness: INSERT INTO t (id, r) VALUES (1, ROW(2, 'a')), (2, ROW(NULL, 'b'))
SELECT (CASE WHEN t.id > 0 THEN t.r::dpr ELSE ROW(1, 'a')::dpr END).x FROM t WHERE (t.r).x IS NOT NULL;

-- name: case_relabel_field_nullable :many
-- expect: ⊤
-- note: without the WHERE, rd's x may be NULL, and the field read keeps it
-- witness: INSERT INTO t (id, rd) VALUES (1, ROW(1, 'a')), (2, ROW(NULL, 'b'))
SELECT (CASE WHEN t.id > 0 THEN t.rd::pr ELSE ROW(1, 'a')::pr END).x FROM t;
