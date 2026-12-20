import typing

TYPES: typing.Final = """\
SELECT
    t.oid                           AS oid,
    ns.nspname                      AS ns,
    t.typname                       AS name,
    t.typtype                       AS kind,
    c.relkind                       AS comp_kind,
    c.oid                           AS relid,

    (CASE WHEN t.typtype = 'd' THEN
        (WITH RECURSIVE typebases(oid, depth) AS (
            SELECT
                t2.typbasetype      AS oid,
                0                   AS depth
            FROM
                pg_type t2
            WHERE
                t2.oid = t.oid

            UNION ALL

            SELECT
                t2.typbasetype      AS oid,
                tb.depth + 1        AS depth
            FROM
                pg_type t2,
                typebases tb
            WHERE
               tb.oid = t2.oid
               AND t2.typbasetype != 0
       ) SELECT oid FROM typebases ORDER BY depth DESC LIMIT 1)

       ELSE NULL
    END)                            AS basetype,

    t.typelem                       AS elemtype,
    t.typcategory::text             AS category,
    COALESCE(
        range_t.rngsubtype,
        multirange_t.rngsubtype)    AS range_subtype,
    attrs.attributes                AS attributes
FROM
    pg_catalog.pg_type AS t
    INNER JOIN pg_catalog.pg_namespace ns ON (
        ns.oid = t.typnamespace)
    LEFT JOIN pg_class c
        ON t.typtype = 'c' AND c.reltype = t.oid
    LEFT JOIN LATERAL (
        SELECT
            jsonb_agg(jsonb_build_object(
                'attr_type', a.atttypid::int,
                'name',      a.attname,
                'position',  a.attnum,
                'nullable',  NOT a.attnotnull OR EXISTS (
                    SELECT FROM pg_constraint k
                    WHERE k.conrelid = a.attrelid
                      AND k.contype = 'n'
                      AND k.conkey = ARRAY[a.attnum]
                      AND (NOT k.convalidated
                           OR (k.connoinherit AND c.relhassubclass)))
            ) ORDER BY a.attnum)                       AS attributes
        FROM pg_attribute a
        WHERE a.attrelid = c.oid
          AND a.attnum > 0
          AND NOT a.attisdropped
    ) attrs ON true
    LEFT JOIN pg_range range_t ON (
        t.oid = range_t.rngtypid
    )
    LEFT JOIN pg_range multirange_t ON (
        t.oid = multirange_t.rngmultitypid
    )
ORDER BY t.oid;
"""

OPERATORS: typing.Final = """\
WITH readings AS (
    SELECT a.amopopr AS opno, a.amopfamily AS family, a.amopstrategy::int AS cmptype
    FROM pg_catalog.pg_amop AS a
    JOIN pg_catalog.pg_am AS m ON m.oid = a.amopmethod AND m.amname = 'btree'

    UNION ALL

    SELECT o.oid, a.amopfamily, 6
    FROM pg_catalog.pg_operator AS o
    JOIN pg_catalog.pg_amop AS a ON a.amopopr = o.oprnegate AND a.amopstrategy = 3
    JOIN pg_catalog.pg_am AS m ON m.oid = a.amopmethod AND m.amname = 'btree'
    WHERE NOT EXISTS (
        SELECT FROM pg_catalog.pg_amop AS b
        WHERE b.amopopr = o.oid AND b.amopmethod = m.oid)
),
chosen AS (
    SELECT DISTINCT ON (r.opno) r.opno, r.family, r.cmptype
    FROM readings AS r
    JOIN pg_catalog.pg_operator AS o ON o.oid = r.opno
    LEFT JOIN pg_catalog.pg_opclass AS c
        ON c.opcfamily = r.family AND c.opcintype = o.oprleft AND c.opcdefault
    ORDER BY r.opno, c.oid IS NULL, r.family
)
SELECT o.oid AS opno, ch.family, ch.cmptype
FROM pg_catalog.pg_operator AS o
LEFT JOIN chosen AS ch ON ch.opno = o.oid
ORDER BY o.oid;
"""


TYPE_ENUM: typing.Final = """\
SELECT
    t.oid AS oid,
  ARRAY_AGG(e.enumlabel ORDER BY e.enumsortorder) AS values
FROM 
    pg_type AS t
JOIN pg_enum AS e ON
    e.enumtypid = t.oid
JOIN pg_namespace AS n ON
    n.oid = t.typnamespace
    AND NOT n.nspname IN ('pg_catalog', 'information_schema')
GROUP BY
  t.oid
"""

PREPARED_RESULT_TYPES = """\
SELECT name, coalesce(result_types::oid[], '{}'::oid[]) AS result_types
FROM pg_catalog.pg_prepared_statements
WHERE name = any($1::text[])
"""


TREE_EXTENSION: typing.Final = """\
SELECT pg_catalog.to_regprocedure('pg_catalog.sqlforge_tree(text)') IS NOT NULL
"""

STATEMENT_TREES: typing.Final = """\
SELECT pg_catalog.sqlforge_tree(s.name)
FROM unnest($1::text[]) WITH ORDINALITY AS s(name, n)
ORDER BY s.n
"""
