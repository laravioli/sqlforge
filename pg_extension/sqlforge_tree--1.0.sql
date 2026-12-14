\echo Use "CREATE EXTENSION sqlforge_tree" to load this file. \quit
CREATE FUNCTION sqlforge_tree(name text) RETURNS text
AS 'MODULE_PATHNAME', 'sqlforge_tree'
LANGUAGE C STRICT VOLATILE PARALLEL UNSAFE;
