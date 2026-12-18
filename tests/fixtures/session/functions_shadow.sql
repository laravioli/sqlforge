-- user functions and operators named like built-ins
-- written for the functions / aggregates / windows / arrays update; every answer was checked
-- against PostgreSQL's rows on random data sets (see the report)
-- search_path: ext, ext_shadow

-- name: u_shadow_lower :many
-- expect: NN
-- note: pg_catalog.lower(text) wins over ext_shadow.lower(text) (same signature, pg_catalog first). Engine: ext_shadow.lower(text) may run for any lower(): the engine doesn't know argument types, nor that the built-in of the same signature wins
SELECT lower(t.s2) FROM t;

-- name: u_shadow_count :many
-- expect: ⊤ NN
SELECT count(t.s2), t.id FROM t;

-- name: u_shadow_plus :many
-- expect: NUL
-- note: ext_shadow.+ is nullif(a, b): s2 + s2 is nullif(s2, s2), NULL for every s2 (NOT NULL) (corrected 2026-12-17, was ⊤)
SELECT t.s2 + t.s2 FROM t;

-- name: u_shadow_cast :many
-- expect: ⊤ NN
-- note: int::ext.pair runs the user cast ext_shadow.int_to_pair (NULL when x > 1); '(1,a)' is read by record_in
SELECT t.i2::ext.pair AS p, '(1,a)'::ext.pair AS q FROM t;

-- name: u_shadow_count_lateral :many
-- expect: NUL
-- note: count(t2.s2) picks the user's count(text), a plain function: the subquery has no row, so l is padded. Engine: count() may be the user's plain count(text): the subquery may have no row
SELECT l.one FROM t LEFT JOIN LATERAL (SELECT count(t2.s2) AS c, 1 AS one FROM t t2 WHERE false) l ON true;

-- name: o_literal_cast :many
-- expect: ⊤ NN NUL
-- note: int::ext.pair runs the user cast; a string literal is read by the type, NULL stays NULL
SELECT t.i2::ext.pair, '(1,a)'::ext.pair, NULL::ext.pair FROM t;
