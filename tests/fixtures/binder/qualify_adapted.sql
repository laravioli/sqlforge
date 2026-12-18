-- name resolution: a qualifier's regression queries that PostgreSQL refused as
-- written (another dialect's tables, or a schema clashing with another file's),
-- adapted onto schema zz_sqlglot, keeping what each tests
-- search_path: zz_sqlglot

-- name: ad_808_inner_name_first :many
-- expect: NN
-- note: a correlated subquery: a, unqualified, is the inner table's (nn.a), x.b the outer one
SELECT a FROM x WHERE a > (SELECT avg(a) FROM nn WHERE nn.b = x.b);

-- name: ad_814_same_table_inner_alias :many
-- expect: NN
-- note: the same table inside and outside: a is x2's, x.b the outer x's
SELECT a FROM x WHERE a > (SELECT avg(a) FROM x AS x2 WHERE x2.b = x.b);

-- name: ad_820_column_named_as_its_table :many
-- expect: NN
-- note: u is the column u of the table u (a column comes before a whole row)
SELECT id FROM tk WHERE id > (SELECT avg(u) FROM u WHERE u.k = tk.k);

-- name: ad_1606_parenthesized_join_with_subquery :many
-- expect: ⊤ ⊤ ⊤
SELECT * FROM ((SELECT c FROM y) CROSS JOIN z);

-- name: ad_369_union_of_stars :many
-- expect: ⊤ ⊤
SELECT y.* FROM y UNION ALL SELECT z.* FROM z;

-- name: ad_802_correlated_outer_alias :many
-- expect: ⊤
SELECT (SELECT n.c FROM y AS n WHERE n.b = m.b) FROM x AS m;

-- name: ad_858_alias_list_over_union :many
-- expect: ⊤ ⊤
-- note: s(c) renames the union's first column; the second keeps b
SELECT * FROM (SELECT * FROM x UNION ALL SELECT * FROM nn) AS s(c);

-- name: ad_858_alias_list_repeats_a_name :many
-- expect: ⊤ ⊤
-- note: s(b) renames a to b: two columns named b, * reads them by position
SELECT * FROM (SELECT * FROM x UNION ALL SELECT * FROM nn) AS s(b);

-- name: ad_1172_using_other_column_unqualified :many
-- expect: ⊤
-- note: b is only x's: read unqualified beside a USING column
SELECT b FROM x JOIN zz USING (a);

-- name: ad_1176_using_other_column_right :many
-- expect: ⊤
SELECT b FROM zz JOIN x USING (a);

-- name: ad_1180_using_column_unqualified :many
-- expect: NN
SELECT a FROM x JOIN zz USING (a);

-- name: ad_1185_full_then_inner_using :many
-- expect: NN
-- note: the inner USING (a) makes the merged a equal to nn.a
-- note: the second USING reads the first join's merged a, COALESCE(x.a, zz.a)
SELECT a FROM x FULL JOIN zz USING (a) JOIN nn USING (a);

-- name: ad_1185_full_then_inner_using_star :many
-- expect: NN ⊤ NN
SELECT * FROM x FULL JOIN zz USING (a) JOIN nn USING (a);

-- name: ad_1239_natural_join_star :many
-- expect: NN ⊤ ⊤
SELECT * FROM x NATURAL JOIN y;

-- name: ad_1244_natural_join_star_reversed :many
-- expect: NN ⊤ ⊤
SELECT * FROM y NATURAL JOIN x;

-- name: ad_1597_nested_parenthesized_joins :many
-- expect: ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤
-- note: names repeat (a, b, c): * reads by position
SELECT * FROM ((x CROSS JOIN ((y CROSS JOIN z) CROSS JOIN (w CROSS JOIN zz))));

-- name: ad_1601_double_parenthesized_subquery :many
-- expect: ⊤ ⊤
SELECT * FROM ((SELECT * FROM x));

-- name: ad_1664_tablesample :many
-- expect: ⊤ ⊤
-- note: REPEATABLE: the same sample for the query and its rewrite
SELECT a, c FROM x TABLESAMPLE SYSTEM (50) REPEATABLE (1) CROSS JOIN y TABLESAMPLE SYSTEM (50) REPEATABLE (1);

-- name: ad_tpch_3 :many
-- expect: NN NN NN NN
-- witness: INSERT INTO region VALUES (1, 'r', 'c'); INSERT INTO nation VALUES (1, 'n', 1, 'c'); INSERT INTO customer VALUES (1, 'c', 'a', 1, '13-1', 10, 'BUILDING', 'c'); INSERT INTO orders VALUES (1, 1, 'F', 1, '1995-03-01', '1-URGENT', 'c', 0, 'c'); INSERT INTO part VALUES (1, 'p', 'm', 'Brand#12', 'PROMO BRASS', 15, 'SM BOX', 1, 'c'); INSERT INTO supplier VALUES (1, 's1', 'a', 1, '13-1', 10, 'c'); INSERT INTO lineitem VALUES (1, 1, 1, 1, 5, 100, 0.06, 0, 'R', 'F', '1995-04-01', '1994-01-02', '1994-01-03', 'DELIVER IN PERSON', 'AIR', 'c')
-- note: the output o_orderdate is the text cast; GROUP BY o_orderdate reads the input column
select l_orderkey, sum(l_extendedprice * (1 - l_discount)) as revenue, CAST(o_orderdate AS TEXT) AS o_orderdate, o_shippriority from customer, orders, lineitem where c_mktsegment = 'BUILDING' and c_custkey = o_custkey and l_orderkey = o_orderkey and o_orderdate < '1995-03-15' and l_shipdate > '1995-03-15' group by l_orderkey, o_orderdate, o_shippriority order by revenue desc, o_orderdate limit 10;
