-- introspection's catalog statements (sqlforge/introspection/stmt.py) on the edge cases of schema
-- intro (db/introspection_stmt.sql): test_introspection_stmt.py runs sqlforge's statements and reads the
-- catalog with these to check what they return

-- name: type_oid :fetchval
-- expect: ⊤
-- witness:
-- witness_params: 'int4'
-- note: a type's oid, by its name
SELECT :name::regtype::oid::int;

-- name: all_type_oids :many
-- expect: NN
-- note: every type's oid (test_types_every_type: TYPES gives them all)
SELECT t.oid::int FROM pg_type t;

-- name: types_by_oid :many
-- expect: NN NN NN NN
-- witness:
-- witness_params: '{23}'
-- note: the kind and schema of each type of a list of oids
SELECT t.oid::int, t.typname, t.typtype::text, n.nspname
FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace
WHERE t.oid = ANY(:oids);

-- name: row_type :fetchval
-- expect: NN
-- witness:
-- witness_params: 'pg_class'
-- note: the row type of a relation (a sequence's included)
SELECT c.reltype::int FROM pg_class c WHERE c.oid = :relation::regclass;

-- name: declared_result_types :many
-- expect: ⊤ ⊤ ⊤ ⊤ ⊤[⊤] ⊤
-- witness: INSERT INTO intro.t (id, nn, fm) VALUES (1, 1, '{[1,2)}')
-- note: a domain, a domain over a composite, a multirange, an enum, an array domain and a cast
-- to a domain: the protocol sends their base types, pg_prepared_statements their declared ones
SELECT t.p, t.d, t.fm, t.m, t.ar, t.p::intro.small_pos FROM intro.t;
