-- ROW(...)::t stored in a view before t gained an attribute: the stored ROW has fewer
-- arguments than t has attributes, and PostgreSQL fills the rest with NULL (findings
-- H.79: the engine raised IndexError)
-- search_path: rows_added

-- name: view_row_added_attribute :many
-- expect: NN NUL
-- note: a is the view's constant 1; c, added after the view, is NULL
-- witness:
SELECT (v.r).a, (v.r).c FROM vrow v;
