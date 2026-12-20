-- the harness's own catalog reads (support/suite.py, data.py, oracle.py), read like every
-- other .sql file of the tests: by sqlforge's loader

-- name: server_version :fetchval
SELECT current_setting('server_version_num')::int;

-- name: type_name :fetchval
-- note: a type as format_type writes it (a parameter's, for its random values)
SELECT format_type(:oid, NULL);

-- name: has_file_fdw :fetchval
-- note: schema_fdw.sql needs the extension and a superuser
SELECT EXISTS (SELECT FROM pg_available_extensions WHERE name = 'file_fdw')
   AND (SELECT r.rolsuper FROM pg_roles r WHERE r.rolname = current_user);

-- name: tables :many
-- note: the base tables of some schemas and their columns, with each column's foreign key
SELECT n.nspname, c.relname, a.attname, a.atttypid, a.attnotnull, a.attidentity = 'a' AS always,
       (SELECT array[rn.nspname, rc.relname, ra.attname]
        FROM pg_constraint k JOIN pg_class rc ON rc.oid = k.confrelid
        JOIN pg_namespace rn ON rn.oid = rc.relnamespace
        JOIN pg_attribute ra ON ra.attrelid = k.confrelid AND ra.attnum = k.confkey[1]
        WHERE k.conrelid = c.oid AND k.contype = 'f' AND k.conkey = array[a.attnum]) AS ref
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
WHERE c.relkind IN ('r', 'p') AND NOT c.relispartition AND n.nspname = ANY(:schemas)
  AND a.attgenerated = ''
ORDER BY n.nspname, c.relname, a.attnum;

-- name: types :many
-- note: what the random data needs of each type: its kind, its base or element type, its
-- fields, its labels. A domain over an array is a domain (its category is its base's, A)
SELECT t.oid, format_type(t.oid, NULL),
       CASE WHEN t.typtype = 'd' THEN 'd'
            WHEN t.typcategory = 'A' THEN 'A' ELSE t.typtype::text END,
       CASE WHEN t.typtype = 'd' THEN t.typbasetype
            WHEN t.typcategory = 'A' THEN t.typelem ELSE t.typbasetype END,
       (SELECT array_agg(a.attname || ':' || a.atttypid ORDER BY a.attnum) FROM pg_attribute a
        WHERE a.attrelid = t.typrelid AND a.attnum > 0 AND NOT a.attisdropped),
       (SELECT array_agg(e.enumlabel ORDER BY e.enumsortorder) FROM pg_enum e
        WHERE e.enumtypid = t.oid)
FROM pg_type t WHERE t.oid = ANY(:oids);

-- name: not_null_columns :many
-- note: each table's NOT NULL columns (attnotnull)
SELECT n.nspname || '.' || c.relname,
       array_agg(a.attname ORDER BY a.attnum) FILTER (WHERE a.attnotnull)
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
WHERE n.nspname NOT IN ('pg_catalog', 'information_schema')
GROUP BY 1;

-- name: reset_search_path :exec
-- note: back to the connection's search path, after a SET for one file's queries
RESET search_path;

-- name: print_rewritten :exec
-- note: each prepare sends the queries it keeps to the client, on one line
-- (test_extension_tree.py's oracle: the throwaway database only, it writes the server log)
SELECT set_config('debug_print_rewritten', 'on', false),
       set_config('debug_pretty_print', 'off', false),
       set_config('client_min_messages', 'log', false);

-- name: stop_printing :exec
-- note: print_rewritten's settings back to the session's own
SELECT set_config(s.name, s.reset_val, false) FROM pg_settings s
WHERE s.name IN ('debug_print_rewritten', 'debug_pretty_print', 'client_min_messages');

-- name: relation_oid :fetchval
-- note: a relation's own oid, by its name
SELECT :name::regclass::oid::int;

-- name: drop_database_without_tree :exec
-- note: test_introspection_tree.py's database without the sqlforge_tree extension
DROP DATABASE IF EXISTS sqlforge_tests_without_tree;

-- name: create_database_without_tree :exec
-- note: from template1, which lacks the extension (the image creates it in its database only)
CREATE DATABASE sqlforge_tests_without_tree;

-- name: result_types :fetchval
-- note: a prepared statement's result columns' types, each as PostgreSQL's exprType gives
-- it (test_tree_nodefuncs.py's oracle; the protocol sends a domain's base instead)
SELECT result_types::oid[] FROM pg_prepared_statements WHERE name = :name;

-- name: type_oid :fetchval
-- note: a type's own oid, by its name
SELECT :name::regtype::oid::int;
