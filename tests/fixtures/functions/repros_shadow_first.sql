-- minimal repros: user functions searched before pg_catalog
-- search_path: ext, ext_shadow, pg_catalog

-- name: repro_010 :many
-- note: now(): a user function first in search_path
SELECT now() AS c;
