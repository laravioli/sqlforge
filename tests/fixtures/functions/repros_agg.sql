-- minimal repros: a user aggregate upper(int)
-- search_path: ext, ext_agg

-- name: repro_028 :many
-- note: user aggregate upper(int) inside a non-strict call
SELECT uf_lax(upper(t.i)) AS c FROM t WHERE t.s2 IS NULL;
