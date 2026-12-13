-- introspection's catalog statements (sqlforge/introspection/stmt.py) on the edge cases of schema
-- intro (db/introspection_stmt.sql): test_introspection_stmt.py runs sqlforge's statements and reads the
-- catalog with these to check what they return

-- name: type_oid :fetchval
-- expect: ⊤
-- note: a type's oid, by its name
SELECT :name::regtype::oid::int;

-- name: types_by_oid :many
-- expect: NN NN NN NN
-- note: the kind and schema of each type of a list of oids
SELECT t.oid::int, t.typname, t.typtype::text, n.nspname
FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace
WHERE t.oid = ANY(:oids);

-- name: row_type :fetchval
-- expect: NN
-- note: the row type of a relation (a sequence's included)
SELECT c.reltype::int FROM pg_class c WHERE c.oid = :relation::regclass;

-- name: declared_result_types :many
-- expect: ⊤ ⊤ ⊤ ⊤ ⊤[⊤] ⊤
-- note: a domain, a domain over a composite, a multirange, an enum, an array domain and a cast
-- to a domain: the protocol sends their base types, pg_prepared_statements their declared ones
SELECT t.p, t.d, t.fm, t.m, t.ar, t.p::intro.small_pos FROM intro.t;
