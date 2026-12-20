-- the objects of specific/tree_nodefuncs.sql (expr_type, each node's type): a domain, a
-- composite type, inheritance, an identity column and a view with a computed column
DROP SCHEMA IF EXISTS tree_nodefuncs CASCADE;
CREATE SCHEMA tree_nodefuncs;
CREATE DOMAIN tree_nodefuncs.positive AS int CHECK (VALUE > 0);
CREATE TYPE tree_nodefuncs.pair AS (a int8, b text);
-- a child's row cast to its parent's row type is a ConvertRowtypeExpr
CREATE TABLE tree_nodefuncs.parent (a int, b text);
CREATE TABLE tree_nodefuncs.child (c int) INHERITS (tree_nodefuncs.parent);
-- an INSERT fills id with a NextValueExpr; ON CONFLICT (id) names it in an InferenceElem;
-- UPDATE ... SET p.a = ... is a FieldStore
CREATE TABLE tree_nodefuncs.item (
    id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    label text,
    n int8,
    p tree_nodefuncs.pair
);
-- RETURNING old.next_id through the view: the rewriter wraps id + 1 in a ReturningExpr
CREATE VIEW tree_nodefuncs.next_ids AS
SELECT i.id, i.id + 1 AS next_id, i.label FROM tree_nodefuncs.item i;
