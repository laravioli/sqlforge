-- a materialized view in FROM (theme 3, findings H.52): PostgreSQL's rewriter leaves it a
-- relation (fireRIRrules skips it), so the tree holds no query for it, and its columns
-- can't be NOT NULL. A perfect engine reads its query (its staleness out of scope)
-- search_path: cm

-- name: matview_row :many
-- expect: NN@cm.m32
-- note: a FROM item's row is never NULL
-- witness: INSERT INTO cm.c32 VALUES (1); REFRESH MATERIALIZED VIEW cm.m32
SELECT m FROM m32 m;

-- name: matview_padded :many
-- expect: NN NUL
-- note: ON false never matches: m32's side is padded, its a always NULL
-- witness: INSERT INTO cm.c32 VALUES (1); REFRESH MATERIALIZED VIEW cm.m32
SELECT c.a, m.a AS ma FROM c32 c LEFT JOIN m32 m ON false;
