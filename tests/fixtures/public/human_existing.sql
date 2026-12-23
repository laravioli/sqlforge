-- human-written queries of the functions update, on what the engine read before it: joins,
-- WHERE facts, IN / ANY / ALL, CASE, COALESCE, subqueries, LATERAL, set operations, CTEs, rows
-- and composites, arrays, parameters. Answers by hand, checked on the data sets

-- name: he_left_join_nullable :many
-- expect: NN ⊤
SELECT u.id, p.display_name FROM users u LEFT JOIN profiles p ON p.user_id = u.id;

-- name: he_left_join_not_null_padded :many
-- expect: NN ⊤
SELECT u.id, p.settings FROM users u LEFT JOIN profiles p ON p.user_id = u.id;

-- name: he_inner_join :many
-- expect: NN NN
SELECT u.id, p.settings FROM users u JOIN profiles p ON p.user_id = u.id;

-- name: he_left_join_where_matched :many
-- expect: NN NN
SELECT u.id, p.settings FROM users u LEFT JOIN profiles p ON p.user_id = u.id WHERE p.user_id IS NOT NULL;

-- name: he_right_join :many
-- expect: ⊤ NN
SELECT p.user_id, u.name FROM profiles p RIGHT JOIN users u ON u.id = p.user_id;

-- name: he_full_join :many
-- expect: ⊤ ⊤
SELECT u.id, o.id FROM users u FULL JOIN orders o ON o.buyer_id = u.id;

-- name: he_full_join_coalesce :many
-- note: an order without a buyer stands alone, buyer_id NULL
-- expect: ⊤
SELECT coalesce(u.id, o.buyer_id) FROM users u FULL JOIN orders o ON o.buyer_id = u.id;

-- name: he_in_subquery :many
-- expect: NN
SELECT u.name FROM users u WHERE u.id IN (SELECT o.user_id FROM orders o);

-- name: he_in_list :many
-- expect: NN
SELECT u.bio FROM users u WHERE u.bio IN ('a', 'b');

-- name: he_not_in_list :many
-- expect: NN
SELECT u.bio FROM users u WHERE u.bio NOT IN ('a', 'b');

-- name: he_not_in_subquery_empty :many
-- note: NOT IN an empty subquery is true, for a NULL bio too
-- expect: ⊤
SELECT u.bio FROM users u WHERE u.bio NOT IN (SELECT po.body FROM posts po);

-- name: he_between :many
-- expect: NN
-- witness: INSERT INTO users (id, name, age) VALUES (1, 'a', 30)
SELECT u.age FROM users u WHERE u.age BETWEEN 18 AND 65;

-- name: he_not_greater :many
-- expect: NN
SELECT u.age FROM users u WHERE NOT (u.age > 30);

-- name: he_is_distinct :many
-- expect: ⊤
SELECT u.age FROM users u WHERE u.age IS DISTINCT FROM 3;

-- name: he_is_not_distinct :many
-- expect: NN
SELECT u.age FROM users u WHERE u.age IS NOT DISTINCT FROM 3;

-- name: he_case_no_else :many
-- expect: ⊤
SELECT CASE WHEN u.age > 18 THEN 'adult' WHEN u.age <= 18 THEN 'minor' END FROM users u;

-- name: he_case_null_first :many
-- expect: NN
SELECT CASE WHEN u.age IS NULL THEN 'unknown' WHEN u.age > 18 THEN 'adult' ELSE 'minor' END FROM users u;

-- name: he_case_simple_where :many
-- note: WHERE mood = 'happy' makes the WHEN 'happy' arm the one taken
-- expect: NN
SELECT CASE u.mood WHEN 'happy' THEN 1 END FROM users u WHERE u.mood = 'happy';

-- name: he_exists :many
-- expect: NN
SELECT EXISTS (SELECT 1 FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: he_scalar_max :many
-- expect: ⊤
SELECT (SELECT max(o.total) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: he_scalar_count :many
-- expect: NN
SELECT (SELECT count(*) FROM orders o WHERE o.user_id = u.id) FROM users u;

-- name: he_scalar_limit :many
-- expect: ⊤
SELECT (SELECT o.id FROM orders o WHERE o.user_id = u.id LIMIT 1) FROM users u;

-- name: he_cte_filter :many
-- expect: NN
WITH t AS (SELECT u.id, u.bio FROM users u WHERE u.bio IS NOT NULL) SELECT t.bio FROM t;

-- name: he_cte_recursive :many
-- engine: bypass
-- expect: NN
WITH RECURSIVE r(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM r WHERE n < 5) SELECT n FROM r;

-- name: he_union :many
-- expect: NN
SELECT u.id FROM users u UNION SELECT o.user_id FROM orders o;

-- name: he_union_all_nullable :many
-- expect: ⊤
SELECT u.bio FROM users u UNION ALL SELECT po.body FROM posts po;

-- name: he_intersect :many
-- expect: NN
SELECT u.name FROM users u INTERSECT SELECT po.title FROM posts po;

-- name: he_except :many
-- expect: ⊤
SELECT u.bio FROM users u EXCEPT SELECT po.body FROM posts po;

-- name: he_derived_filter :many
-- expect: NN
SELECT s.x FROM (SELECT u.age AS x FROM users u WHERE u.age > 0) s;

-- name: he_distinct :many
-- expect: ⊤
SELECT DISTINCT u.mood FROM users u;

-- name: he_order_limit :many
-- expect: NN
SELECT u.id FROM users u ORDER BY u.bio NULLS FIRST LIMIT 5;

-- name: he_composite_field :many
-- expect: ⊤
SELECT (u.addr).city FROM users u;

-- name: he_composite_is_not_null :many
-- note: a row IS NOT NULL when every field is set
-- expect: NN
SELECT (u.addr).city FROM users u WHERE u.addr IS NOT NULL;

-- name: he_composite_field_sets_row :many
-- expect: NN
SELECT u.addr FROM users u WHERE (u.addr).zip IS NOT NULL;

-- name: he_composite_of_table_type :many
-- note: a column of type users holds any users value, not a row of the table
-- expect: ⊤
SELECT t.lead FROM teams t;

-- name: he_whole_row :many
-- expect: NN@public.users
SELECT u FROM users u;

-- name: he_whole_row_padded :many
-- expect: NN ⊤@public.users
SELECT o.id, u FROM orders o LEFT JOIN users u ON u.id = o.buyer_id;

-- name: he_contradiction :many
-- expect: ⊥
SELECT u.id FROM users u WHERE u.bio IS NULL AND u.bio IS NOT NULL;

-- name: he_contradiction_compare :many
-- expect: ⊥
SELECT u.id FROM users u WHERE u.bio = 'a' AND u.bio IS NULL;

-- name: he_coalesce_compare :many
-- expect: NN
SELECT u.bio FROM users u WHERE coalesce(u.bio, 'x') <> 'x';

-- name: he_coalesce_equal_empty :many
-- expect: ⊤
-- witness: ALTER TABLE users DISABLE TRIGGER users_touch; INSERT INTO users (id, name, bio) VALUES (1, 'a', ''); ALTER TABLE users ENABLE TRIGGER users_touch
-- note: a bio '' passes the WHERE too: the trigger users_touch stores none, but a trigger never checks the rows already stored, written before it was created (pg_restore loads the data first) or while it was disabled (corrected 2026-12-23, was NUL)
SELECT u.bio FROM users u WHERE coalesce(u.bio, '') = '';

-- name: he_nullif_where_greater :many
-- note: age > 0 makes age = 0 false
-- expect: NN
SELECT nullif(u.age, 0) FROM users u WHERE u.age > 0;

-- name: he_or_both_set :many
-- expect: NN
SELECT u.age FROM users u WHERE u.age > 3 OR u.age < 1;

-- name: he_or_other_column :many
-- expect: ⊤
SELECT u.age FROM users u WHERE u.age > 3 OR u.bio IS NULL;

-- name: he_param_where :many
-- expect: NN NN
SELECT u.id, u.manager_id FROM users u WHERE u.manager_id = :p1;

-- name: he_param_value :many
-- expect: ⊤ NN
SELECT :p1::int, coalesce(:p2::int, 0);

-- name: he_cross_join_where :many
-- expect: NN NN
SELECT u.id, o.buyer_id FROM users u CROSS JOIN orders o WHERE o.buyer_id = u.id;

-- name: he_limit_zero :many
-- note: LIMIT 0: no row
-- expect: ⊥
-- note: LIMIT 0 is not read
SELECT x.id FROM (SELECT u.id FROM users u LIMIT 0) x;

-- name: he_left_join_grouped :many
-- expect: NN ⊤
SELECT u.id, o.cnt FROM users u LEFT JOIN (SELECT o.user_id, count(*) AS cnt FROM orders o GROUP BY o.user_id) o ON o.user_id = u.id;

-- name: he_left_join_grouped_coalesce :many
-- expect: NN NN
SELECT u.id, coalesce(o.cnt, 0) FROM users u LEFT JOIN (SELECT o.user_id, count(*) AS cnt FROM orders o GROUP BY o.user_id) o ON o.user_id = u.id;

-- name: he_lateral_count_on_true :many
-- note: the lateral side is one row (an aggregate), ON true matches it
-- expect: NN NN
SELECT u.id, c.n FROM users u LEFT JOIN LATERAL (SELECT count(*) AS n FROM orders o WHERE o.user_id = u.id) c ON true;

-- name: he_lateral_count_on_condition :many
-- expect: NN ⊤
SELECT u.id, c.n FROM users u LEFT JOIN LATERAL (SELECT count(*) AS n FROM orders o WHERE o.user_id = u.id) c ON c.n > 0;

-- name: he_lateral_max :many
-- expect: NN ⊤
SELECT u.id, c.m FROM users u CROSS JOIN LATERAL (SELECT max(o.total) AS m FROM orders o WHERE o.user_id = u.id) c;

-- name: he_having_derived :many
-- expect: NN NN
SELECT g.user_id, g.n FROM (SELECT o.user_id, count(*) AS n FROM orders o GROUP BY o.user_id HAVING count(*) > 1) g;

-- name: he_rollup :many
-- engine: bypass
-- expect: ⊤ NN
SELECT o.status, count(*) FROM orders o GROUP BY ROLLUP (o.status);

-- name: he_row_equal :many
-- expect: NN NN
-- witness: INSERT INTO users (id, name, bio, age) VALUES (1, 'n', 'a', 1)
SELECT u.bio, u.age FROM users u WHERE (u.bio, u.age) = ('a', 1);

-- name: he_row_is_not_null :many
-- expect: NN NN
SELECT u.bio, u.age FROM users u WHERE ROW(u.bio, u.age) IS NOT NULL;

-- name: he_row_is_null :many
-- expect: NUL NUL
SELECT u.bio, u.age FROM users u WHERE ROW(u.bio, u.age) IS NULL;

-- name: he_any_array :many
-- expect: NN
SELECT u.age FROM users u WHERE u.age = ANY (ARRAY[1, 2]);

-- name: he_any_array_with_null :many
-- expect: NN
SELECT u.age FROM users u WHERE u.age = ANY (ARRAY[1, NULL]);

-- name: he_all_array :many
-- expect: NN
SELECT u.age FROM users u WHERE u.age <> ALL (ARRAY[1, 2]);

-- name: he_all_empty_array :many
-- note: <> ALL of no element is true, for a NULL age too
-- expect: ⊤
SELECT u.age FROM users u WHERE u.age <> ALL ('{}'::int[]);

-- name: he_values_from :many
-- expect: ⊤
SELECT v.n FROM (VALUES (1), (NULL)) AS v(n);

-- name: he_where_scalar_subquery :many
-- expect: NN
SELECT u.id FROM users u WHERE u.id = (SELECT max(o.user_id) FROM orders o);

-- name: he_correlated_value :many
-- expect: ⊤
SELECT (SELECT u.bio FROM users u WHERE u.id = o.buyer_id) FROM orders o;

-- name: he_not_exists :many
-- expect: ⊥ ⊥
-- note: buyer_id is a foreign key to users (ON DELETE SET NULL): a buyer_id that is not NULL always has its user, so NOT EXISTS never holds (corrected 2026-12-17, was NN NN)
SELECT o.id, o.buyer_id FROM orders o WHERE o.buyer_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM users u WHERE u.id = o.buyer_id);

-- name: he_row_value :many
-- expect: NN NN
SELECT u.id, ROW(u.bio, u.age) FROM users u;

-- name: he_composite_fields_concat :many
-- expect: NN
SELECT (u.addr).street || ', ' || (u.addr).city FROM users u WHERE u.addr IS NOT NULL;

-- name: he_array_of_rows_element :many
-- expect: ⊤
SELECT t.members[1] FROM teams t WHERE t.members IS NOT NULL;

-- name: he_cardinality_not_null :many
-- expect: NN
SELECT cardinality(t.tags) FROM teams t;

-- name: he_join_product :many
-- expect: ⊤ NN
SELECT p.price * oi.qty, coalesce(oi.price, p.price, 0) FROM order_items oi JOIN products p ON p.id = oi.product_id;

-- name: he_left_join_foreign_key :many
-- note: order_items.product_id is a NOT NULL foreign key to products: every item has its product
-- expect: NN NN
-- note: the engine reads no foreign keys
SELECT oi.qty, p.sku FROM order_items oi LEFT JOIN products p ON p.id = oi.product_id;

-- name: he_like :many
-- expect: NN
SELECT u.bio FROM users u WHERE u.bio LIKE 'a%';

-- name: he_ilike_or_null :many
-- expect: ⊤
SELECT u.bio FROM users u WHERE u.bio ILIKE '%x%' OR u.bio IS NULL;

-- name: he_regex :many
-- expect: NN
SELECT u.bio FROM users u WHERE u.bio ~ '^a';

-- name: he_array_contains :many
-- expect: NN[⊤]
SELECT po.tags FROM posts po WHERE po.tags @> ARRAY['a'];

-- name: he_self_join_alias :many
-- expect: NN ⊤
SELECT a.name, b.name FROM users a LEFT JOIN users b ON b.id = a.manager_id;

-- name: he_self_join_where :many
-- expect: NN NN
SELECT a.name, b.name FROM users a JOIN users b ON b.id = a.manager_id WHERE a.manager_id IS NOT NULL;

-- name: he_three_way_left :many
-- expect: NN ⊤ ⊤
SELECT u.id, o.id, oi.qty FROM users u LEFT JOIN orders o ON o.user_id = u.id LEFT JOIN order_items oi ON oi.order_id = o.id;

-- name: he_left_then_inner :many
-- note: the inner join on o.id drops the rows where o was padded
-- expect: NN NN NN
SELECT u.id, o.id, oi.qty FROM users u LEFT JOIN orders o ON o.user_id = u.id JOIN order_items oi ON oi.order_id = o.id;

-- name: he_comma_lateral_subquery :many
-- expect: NN NN
SELECT u.id, s.n FROM users u, LATERAL (SELECT count(*) AS n FROM posts p WHERE p.author_id = u.id) s;

-- name: he_cte_used_twice :many
-- expect: NN ⊤
WITH m AS (SELECT u.id, u.bio FROM users u) SELECT a.id, b.bio FROM m a LEFT JOIN m b ON b.id = a.id + 1;

-- name: he_group_by_having_where :many
-- expect: NN NN
SELECT o.status, count(*) FROM orders o WHERE o.total IS NOT NULL GROUP BY o.status HAVING max(o.total) > 0;

-- name: he_exists_in_select_and_where :many
-- expect: NN
SELECT u.id FROM users u WHERE EXISTS (SELECT 1 FROM posts p WHERE p.author_id = u.id AND p.body IS NULL);

-- name: he_any_subquery :many
-- expect: NN
SELECT u.age FROM users u WHERE u.age > ANY (SELECT o.id FROM orders o);
