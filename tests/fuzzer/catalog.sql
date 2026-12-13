-- the fuzzer's catalog reads, read like every other .sql file of the tests: by sqlforge's
-- loader

-- name: signatures :many
-- note: every function, aggregate and window function of pg_catalog and the function fuzzer's
-- schemas, with what function_calls.py needs to call it (function_calls.load_sigs)
SELECT lower(p.proname), n.nspname, p.prokind::text, p.proargtypes::regtype[]::text[],
       p.proargnames, p.proargmodes::text[], p.provariadic <> 0, p.pronargdefaults,
       p.prorettype::regtype::text, p.proretset, p.proisstrict, p.provolatile::text,
       coalesce(a.aggkind::text, ''), coalesce(a.aggnumdirectargs, 0)
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
LEFT JOIN pg_aggregate a ON a.aggfnoid = p.oid
WHERE p.prokind IN ('f', 'a', 'w') AND n.nspname IN ('pg_catalog', 'ext', 'ext_shadow')
ORDER BY p.oid;

-- name: overloads :many
-- note: the pg_catalog overloads of some names, set-returning and variadic ones left out
-- (test_functions.py)
SELECT lower(p.proname), p.prokind::text, p.proargtypes::regtype[]::text[]
FROM pg_proc p
WHERE p.pronamespace = 'pg_catalog'::regnamespace AND NOT p.proretset
  AND p.prokind IN ('f', 'a') AND lower(p.proname) = ANY(:names) AND p.provariadic = 0;
