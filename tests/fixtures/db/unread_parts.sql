-- the views expressions/unread_parts.sql reads
DROP SCHEMA IF EXISTS unread CASCADE;
CREATE SCHEMA unread;
-- grouping sets, which the engine doesn't read yet: a view it can't plan
CREATE VIEW unread.rollup AS
    SELECT v.k, count(*) AS n FROM (VALUES (1), (2)) v(k) GROUP BY ROLLUP (v.k);
