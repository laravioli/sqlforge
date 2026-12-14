-- minimal repros: user functions searched before pg_catalog
-- search_path: ext, ext_shadow, pg_catalog

-- name: repro_010 :many
-- expect: NUL
-- note: ext_shadow.now() comes before pg_catalog's: NULL::timestamptz
-- note: now(): a user function first in search_path
SELECT now() AS c;
