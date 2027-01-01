PREPARED_RESULT_TYPES = """\
SELECT name
     , COALESCE(CAST(result_types AS oid[])
              , CAST('{}' AS oid[])) AS result_types
FROM pg_catalog.pg_prepared_statements
WHERE name = ANY(CAST($1 AS text[]))
"""


TREE_EXTENSION = """\
SELECT pg_catalog.to_regprocedure('pg_catalog.sqlforge_tree(text)') IS NOT NULL
"""

STATEMENT_TREES = """\
SELECT pg_catalog.sqlforge_tree(s.name)
FROM unnest(CAST($1 AS text[])) WITH ORDINALITY AS s (name, n)
ORDER BY s.n
"""

TYPES = """\
SELECT t.oid AS oid
     , ns.nspname AS ns
     , t.typname AS name
     , t.typtype AS kind
     , c.relkind AS comp_kind
     , c.oid AS relid
     , dom.basetype AS basetype
     , COALESCE(dom.not_null, FALSE) AS "notnull"
     , t.typelem AS elemtype
     ,     t.typelem <> 0
       AND t.typsubscript = CAST('pg_catalog.array_subscript_handler' AS regproc) AS is_array
     , COALESCE(range_t.rngsubtype, multirange_t.rngsubtype) AS range_subtype
     , attrs.attributes AS attributes
     , NULLIF(CAST(t.typsubscript AS oid)
            , 0) AS subscript
FROM pg_catalog.pg_type AS t
     INNER JOIN pg_catalog.pg_namespace AS ns ON ns.oid = t.typnamespace
     LEFT JOIN (WITH RECURSIVE
                     chain(  oid, basetype, not_null, depth) AS (
                       SELECT d.oid
                            , d.typbasetype
                            , d.typnotnull
                            , 0
                       FROM pg_catalog.pg_type AS d
                       WHERE d.typtype = 'd'

                       UNION ALL

                       SELECT chain.oid
                            , d.typbasetype
                            , chain.not_null OR d.typnotnull
                            , chain.depth + 1
                       FROM chain
                            INNER JOIN pg_catalog.pg_type AS d ON d.oid = chain.basetype
                       WHERE d.typtype = 'd'
                     )
                  SELECT DISTINCT ON (oid) oid
                                         , basetype
                                         , not_null
                  FROM chain
                  ORDER BY oid
                         , depth DESC) AS dom ON dom.oid = t.oid
     LEFT JOIN pg_class AS c ON t.typtype = 'c'
                            AND c.reltype = t.oid
     LEFT JOIN (SELECT a.attrelid
                     , json_agg(json_build_object('attr_type'
                                                , CAST(a.atttypid AS integer)
                                                , 'name'
                                                , a.attname
                                                , 'position'
                                                , a.attnum
                                                , 'nullable'
                                                , NOT a.attnotnull
                                               OR (a.attrelid
                                                 , ARRAY[a.attnum]) IN (SELECT k.conrelid
                                                                             , k.conkey
                                                                        FROM pg_constraint AS k
                                                                             INNER JOIN pg_class AS kr ON kr.oid = k.conrelid
                                                                        WHERE k.contype = 'n'
                                                                          AND (NOT k.convalidated
                                                                            OR (k.connoinherit AND kr.relhassubclass)))) ORDER BY a.attnum) AS attributes
                FROM pg_attribute AS a
                     INNER JOIN pg_class AS r ON r.oid = a.attrelid
                                             AND r.reltype <> 0
                WHERE a.attnum > 0
                  AND NOT a.attisdropped
                GROUP BY a.attrelid) AS attrs ON attrs.attrelid = c.oid
     LEFT JOIN pg_range AS range_t ON t.oid = range_t.rngtypid
     LEFT JOIN pg_range AS multirange_t ON t.oid = multirange_t.rngmultitypid
ORDER BY t.oid
"""

TYPE_ENUM = """\
SELECT t.oid AS oid
     , array_agg(e.enumlabel ORDER BY e.enumsortorder) AS values
FROM pg_type AS t
     INNER JOIN pg_enum AS e ON e.enumtypid = t.oid
     INNER JOIN pg_namespace AS n ON n.oid = t.typnamespace
                                 AND NOT n.nspname IN ('pg_catalog', 'information_schema')
GROUP BY t.oid
"""


ROUTINES = """\
SELECT p.oid AS oid
     , CAST(p.prokind AS text) AS kind
     , p.proisstrict AS strict
     , CAST(p.provolatile AS text) AS volatility
     , p.proretset AS retset
     , ARRAY(SELECT a.t
             FROM unnest(p.proallargtypes, p.proargmodes) WITH ORDINALITY AS a(t, m, i)
             WHERE a.m IN ('o', 'b', 't')
             ORDER BY a.i) AS out
     , CAST(a.aggtransfn AS oid) AS transfn
     , a.agginitval IS NULL AS initnull
     , NULLIF(CAST(a.aggfinalfn AS oid)
            , 0) AS finalfn
     , NULLIF(CAST(a.aggmtransfn AS oid)
            , 0) AS mtransfn
     , a.aggminitval IS NULL AS minitnull
     , NULLIF(CAST(a.aggmfinalfn AS oid)
            , 0) AS mfinalfn
     ,     a.aggmfinalmodify = 'r'
       AND a.aggfinalmodify <> 'r' AS moving_forced
FROM pg_catalog.pg_proc AS p
     LEFT JOIN pg_catalog.pg_aggregate AS a ON a.aggfnoid = p.oid
WHERE p.prokind <> 'p'
ORDER BY p.prokind = 'a', p.oid
"""

BTREE_COMPARISONS = """\
WITH readings AS (
       SELECT a.amopopr AS opno
            , a.amopfamily AS opfamily
            , CAST(a.amopstrategy AS integer) AS cmptype
            , a.amoplefttype AS lefttype
            , a.amoprighttype AS righttype
       FROM pg_catalog.pg_amop AS a
            INNER JOIN pg_catalog.pg_am AS m ON m.oid = a.amopmethod
                                            AND m.amname = 'btree'

       UNION ALL

       SELECT o.oid
            , a.amopfamily
            , 6
            , a.amoplefttype
            , a.amoprighttype
       FROM pg_catalog.pg_operator AS o
            INNER JOIN pg_catalog.pg_amop AS a ON a.amopopr = o.oprnegate
                                              AND a.amopstrategy = 3
            INNER JOIN pg_catalog.pg_am AS m ON m.oid = a.amopmethod
                                            AND m.amname = 'btree'
       WHERE NOT EXISTS (SELECT
                         FROM pg_catalog.pg_amop AS b
                         WHERE b.amopopr = o.oid
                           AND b.amopmethod = m.oid)
     )
  SELECT DISTINCT ON (opno) opno
                          , opfamily
                          , cmptype
                          , lefttype
                          , righttype
  FROM readings
  ORDER BY opno
         , opfamily
"""
COMPARISON_SUPPORT_FUNCTIONS = """\
SELECT p.amprocfamily AS opfamily
     , p.amproclefttype AS lefttype
     , p.amprocrighttype AS righttype
     , CAST(p.amproc AS oid) AS proc
FROM pg_catalog.pg_amproc AS p
     INNER JOIN pg_catalog.pg_opfamily AS f ON f.oid = p.amprocfamily
     INNER JOIN pg_catalog.pg_am AS m ON m.oid = f.opfmethod
                                     AND m.amname = 'btree'
WHERE p.amprocnum = 1
ORDER BY p.amprocfamily
       , p.amproclefttype
       , p.amprocrighttype
"""
