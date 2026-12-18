-- features the engine already had (no regression)
-- written for the functions / aggregates / windows / arrays update; every answer was checked
-- against PostgreSQL's rows on random data sets (see the report)

-- name: x_plain :many
-- expect: NN NN ⊤
SELECT u.id, u.name, u.email FROM users u;

-- name: x_where_not_null :many
-- expect: NN
SELECT u.email FROM users u WHERE u.email IS NOT NULL;

-- name: x_where_cmp :many
-- expect: NN
-- witness: INSERT INTO users (id, name, age) VALUES (1, 'a', 30)
SELECT u.age FROM users u WHERE u.age > 18;

-- name: x_where_or :many
-- expect: ⊤
SELECT u.age FROM users u WHERE u.age > 18 OR u.bio IS NULL;

-- name: x_where_and :many
-- expect: NN NN
SELECT u.age, u.bio FROM users u WHERE u.age > 1 AND u.bio <> '';

-- name: x_where_not_is_null :many
-- expect: NN
SELECT u.email FROM users u WHERE NOT (u.email IS NULL);

-- name: x_left_join :many
-- expect: NN ⊤ ⊤
SELECT u.id, p.display_name, p.settings FROM users u LEFT JOIN profiles p ON p.user_id = u.id;

-- name: x_left_join_matched :many
-- expect: NN
SELECT p.settings FROM users u LEFT JOIN profiles p ON p.user_id = u.id WHERE p.user_id IS NOT NULL;

-- name: x_inner_join :many
-- expect: NN NN
SELECT o.id, u.name FROM orders o JOIN users u ON u.id = o.buyer_id;

-- name: x_right_join :many
-- expect: ⊤ NN
SELECT u.name, o.id FROM users u RIGHT JOIN orders o ON o.buyer_id = u.id;

-- name: x_full_join :many
-- expect: ⊤ ⊤
SELECT u.id, o.id FROM users u FULL JOIN orders o ON o.buyer_id = u.id;

-- name: x_cross_join :many
-- expect: NN NN
SELECT u.name, p.sku FROM users u CROSS JOIN products p;

-- name: x_case_no_else :many
-- expect: ⊤
-- witness: INSERT INTO users (id, name, age) VALUES (1, 'a', 30)
SELECT CASE WHEN u.age > 18 THEN 'adult' END FROM users u;

-- name: x_case_else :many
-- expect: NN
SELECT CASE WHEN u.age > 18 THEN 'adult' ELSE 'minor' END FROM users u;

-- name: x_case_guard :many
-- expect: NN
SELECT CASE WHEN u.email IS NOT NULL THEN u.email ELSE 'none' END FROM users u;

-- name: x_coalesce_two :many
-- expect: ⊤
SELECT COALESCE(u.email, u.bio) FROM users u;

-- name: x_nullif :many
-- expect: ⊤
SELECT NULLIF(u.name, '') FROM users u;

-- name: x_in_list :many
-- expect: NN
SELECT u.age FROM users u WHERE u.age IN (1, 2, 3);

-- name: x_between :many
-- expect: NN
SELECT u.age FROM users u WHERE u.age BETWEEN 1 AND 10;

-- name: x_exists :many
-- expect: NN
SELECT u.id FROM users u WHERE EXISTS (SELECT 1 FROM orders o WHERE o.buyer_id = u.id);

-- name: x_scalar_sub :many
-- expect: NN ⊤
SELECT u.id, (SELECT p.display_name FROM profiles p WHERE p.user_id = u.id) FROM users u;

-- name: x_derived :many
-- expect: NN
SELECT x.e FROM (SELECT u.email AS e FROM users u WHERE u.email IS NOT NULL) x;

-- name: x_derived_outer_where :many
-- expect: NN
SELECT x.e FROM (SELECT u.email AS e FROM users u) x WHERE x.e LIKE '%@%';

-- name: x_cte :many
-- expect: NN
WITH c AS (SELECT u.email AS e FROM users u) SELECT c.e FROM c WHERE c.e IS NOT NULL;

-- name: x_param_text :many
-- expect: ⊤
-- witness:
-- witness_params: 'a'
-- params: NULL
SELECT :p1::text;

-- name: x_param_where :many
-- expect: NN NN
SELECT u.id, u.email FROM users u WHERE u.email = :p1;

-- name: x_cast_nullable :many
-- expect: ⊤
SELECT u.age::text FROM users u;

-- name: x_cast_nn :many
-- expect: NN
SELECT u.id::text FROM users u;

-- name: x_arith_nullable :many
-- expect: ⊤
SELECT u.age + 1 FROM users u;

-- name: x_arith_nn :many
-- expect: NN
SELECT u.id * 2 FROM users u;

-- name: x_concat_nullable :many
-- expect: ⊤
SELECT u.name || ' ' || u.email FROM users u;

-- name: x_concat_nn :many
-- expect: NN
SELECT u.name || '!' FROM users u;

-- name: x_whole_row :many
-- expect: NN@public.users
SELECT u FROM users u;

-- name: x_field :many
-- expect: ⊤
SELECT (u.addr).city FROM users u;

-- name: x_is_distinct :many
-- expect: NN
SELECT u.email IS DISTINCT FROM 'a' FROM users u;

-- name: x_bool_nullable :many
-- expect: ⊤
SELECT u.age > 18 FROM users u;

-- name: x_bool_nn :many
-- expect: NN
SELECT u.id > 1 FROM users u;

-- name: x_row_compare :many
-- expect: NN NN
SELECT o.id, o.placed FROM orders o WHERE (o.placed, o.id) > (:p1, :p2);

-- name: x_greatest :many
-- expect: NN
SELECT GREATEST(u.age, 0) FROM users u;

-- name: x_domain_col :many
-- expect: NN
SELECT p.price FROM store.products p;

-- name: x_enum_col :many
-- expect: ⊤
SELECT u.mood FROM users u;

-- name: x_join_chain :many
-- expect: NN NN NN
SELECT o.id, oi.qty, p.name FROM orders o JOIN order_items oi ON oi.order_id = o.id JOIN products p ON p.id = oi.product_id;

-- name: x_left_chain :many
-- expect: NN ⊤
SELECT o.id, oi.qty FROM orders o LEFT JOIN order_items oi ON oi.order_id = o.id;

-- name: x_left_where_joined :many
-- expect: NN
SELECT oi.qty FROM orders o LEFT JOIN order_items oi ON oi.order_id = o.id WHERE oi.qty > 1;

-- name: x_coalesce_left :many
-- expect: NN
SELECT COALESCE(oi.qty, 0) FROM orders o LEFT JOIN order_items oi ON oi.order_id = o.id;

-- name: x_case_bool :many
-- expect: NN
SELECT CASE WHEN x.b2 THEN 1 ELSE 0 END FROM cmp.t1 x;

-- name: x_order_limit :many
-- expect: ⊤
SELECT u.email FROM users u ORDER BY u.id LIMIT 10;

-- name: x_coalesce_scalar_sub :many
-- expect: NN NN
SELECT u.id, COALESCE((SELECT max(o.total) FROM orders o WHERE o.buyer_id = u.id), 0) FROM users u;

-- name: x_pz_composite_field :many
-- expect: ⊤ ⊤
SELECT (t.rn).x, (t.r).y FROM pz.t t;

-- name: x_pz_where_field :many
-- expect: NN
SELECT (t.r).x FROM pz.t t WHERE (t.r).x IS NOT NULL;

-- name: x_fz_nested :many
-- expect: ⊤
SELECT (n.p).x FROM fz.nest n;

-- name: x_store_left_coalesce :many
-- expect: NN
SELECT COALESCE(p.discount_price, p.price) FROM store.products p;

-- name: x_ilike :many
-- expect: NN
SELECT u.email FROM users u WHERE u.email ILIKE :p1;

-- name: x_not_in_list :many
-- expect: NN
SELECT u.age FROM users u WHERE u.age NOT IN (1, 2);

-- name: x_case_simple :many
-- expect: ⊤
SELECT CASE u.mood WHEN 'sad' THEN 1 WHEN 'ok' THEN 2 END FROM users u;

-- name: x_app_left_where_is_null :many
-- expect: NN NUL
SELECT u.id, o.id FROM app.users u LEFT JOIN app.orders o ON o.user_id = u.id WHERE o.id IS NULL;

-- name: x_app_coalesce_name :many
-- expect: NN
SELECT COALESCE(u.name, u.email) FROM app.users u;

-- name: x_cmp_or_both :many
-- expect: NN
SELECT x.i2 FROM cmp.t1 x WHERE x.i2 > 1 OR x.i2 < -1;

-- name: x_union_mixed :many
-- expect: ⊤
SELECT u.email AS v FROM users u UNION ALL SELECT 'x';

-- name: x_union_nn :many
-- expect: NN
SELECT u.name AS v FROM users u UNION ALL SELECT p.sku FROM products p;


-- name: x_left_coalesce :many
-- expect: NN NN
SELECT u.id, COALESCE(p.display_name, u.name) FROM users u LEFT JOIN profiles p ON p.user_id = u.id;

-- name: x_left_chain3 :many
-- expect: NN ⊤ ⊤
SELECT o.id, u.name, p.display_name FROM orders o LEFT JOIN users u ON u.id = o.buyer_id LEFT JOIN profiles p ON p.user_id = u.id;

-- name: x_left_where_right :many
-- expect: NN
SELECT u.name FROM orders o LEFT JOIN users u ON u.id = o.buyer_id WHERE u.name LIKE 'a%';

-- name: x_inner_fk :many
-- expect: NN
SELECT o.buyer_id FROM orders o JOIN users u ON u.id = o.buyer_id;

-- name: x_full_coalesce :many
-- expect: ⊤
SELECT COALESCE(u.id, o.buyer_id) FROM users u FULL JOIN orders o ON o.buyer_id = u.id;

-- name: x_distinct_from_null :many
-- expect: NN
SELECT u.email FROM users u WHERE u.email IS DISTINCT FROM NULL;

-- name: x_not_distinct :many
-- expect: ⊤
SELECT u.email FROM users u WHERE u.email IS NOT DISTINCT FROM u.bio;

-- name: x_not_in_where :many
-- expect: NN
SELECT u.age FROM users u WHERE u.age NOT IN (1, 2);

-- name: x_in_subquery :many
-- expect: NN
SELECT o.buyer_id FROM orders o WHERE o.buyer_id IN (SELECT u.id FROM users u);

-- name: x_not_exists :many
-- expect: NN ⊤
SELECT u.id, u.email FROM users u WHERE NOT EXISTS (SELECT 1 FROM orders o WHERE o.buyer_id = u.id);

-- name: x_case_nested :many
-- expect: NN
SELECT CASE WHEN u.age IS NULL THEN 0 WHEN u.age > 10 THEN u.age ELSE -u.age END FROM users u;

-- name: x_case_simple_else :many
-- expect: NN
SELECT CASE u.age WHEN 1 THEN 'one' WHEN 2 THEN 'two' ELSE 'many' END FROM users u;

-- name: x_case_simple_no_else :many
-- expect: ⊤
SELECT CASE u.age WHEN 1 THEN u.email END FROM users u;

-- name: x_coalesce_three :many
-- expect: NN
SELECT COALESCE(u.email, u.bio, 'n/a') FROM users u;

-- name: x_greatest_literal :many
-- expect: NN
SELECT GREATEST(u.age, 0) FROM users u;

-- name: x_least_nullable :many
-- expect: ⊤
SELECT LEAST(u.age, u.manager_id) FROM users u;

-- name: x_concat_chain :many
-- expect: ⊤
SELECT u.name || ' <' || u.email || '>' FROM users u;

-- name: x_concat_guarded :many
-- expect: NN
SELECT u.name || u.email FROM users u WHERE u.email IS NOT NULL;

-- name: x_bool_value_nullable :many
-- expect: ⊤
SELECT u.age > 18 FROM users u;

-- name: x_bool_value_nn :many
-- expect: NN
SELECT u.id > 18 FROM users u;

-- name: x_is_true_value :many
-- expect: NN
SELECT (u.age > 18) IS TRUE FROM users u;

-- name: x_in_value :many
-- expect: ⊤
SELECT u.age IN (1, 2) FROM users u;

-- name: x_union_all_mixed :many
-- expect: ⊤
SELECT u.email FROM users u UNION ALL SELECT u.name FROM users u;

-- name: x_intersect_nn :many
-- expect: NN
SELECT u.email FROM users u INTERSECT SELECT u2.name FROM users u2;

-- name: x_except_nullable :many
-- expect: ⊤
SELECT u.email FROM users u EXCEPT SELECT u2.bio FROM users u2;

-- name: x_cte_twice :many
-- expect: ⊤ NN
WITH c AS (SELECT u.id, u.email FROM users u) SELECT a.email, b.id FROM c a JOIN c b ON a.id = b.id;

-- name: x_derived_filtered :many
-- expect: NN
SELECT x.age FROM (SELECT u.age FROM users u WHERE u.age IS NOT NULL) x;

-- name: x_derived_left :many
-- expect: NN ⊤
SELECT u.id, x.total FROM users u LEFT JOIN (SELECT o.buyer_id, o.total FROM orders o WHERE o.total IS NOT NULL) x ON x.buyer_id = u.id;

-- name: x_lateral_cross :many
-- expect: NN NN
SELECT u.id, l.total FROM users u CROSS JOIN LATERAL (SELECT o.total FROM orders o WHERE o.buyer_id = u.id AND o.total IS NOT NULL) l;

-- name: x_lateral_left :many
-- expect: NN ⊤
SELECT u.id, l.total FROM users u LEFT JOIN LATERAL (SELECT o.total FROM orders o WHERE o.buyer_id = u.id) l ON true;

-- name: x_scalar_sub_nn_col :many
-- expect: ⊤
SELECT (SELECT o.status FROM orders o WHERE o.id = 1) FROM users u;

-- name: x_exists_value :many
-- expect: NN
SELECT EXISTS (SELECT 1 FROM orders o WHERE o.buyer_id = u.id) FROM users u;

-- name: x_between_symmetric :many
-- expect: NN
SELECT u.age FROM users u WHERE u.age BETWEEN SYMMETRIC 10 AND 1;

-- name: x_ilike_where :many
-- expect: NN
SELECT u.bio FROM users u WHERE u.bio ILIKE '%x%';

-- name: x_param_coalesce :many
-- expect: NN
-- params: NULL
SELECT COALESCE(:p1::text, 'x');

-- name: x_param_guarded :many
-- expect: NN
-- witness:
-- witness_params: 1
-- params: NULL
SELECT :p1::int + 1 WHERE :p1::int IS NOT NULL;

-- name: x_nullif_nn_col :many
-- expect: ⊤
SELECT NULLIF(u.id, 0) FROM users u;

-- name: x_where_is_true :many
-- expect: NN
SELECT u.age FROM users u WHERE (u.age > 1) IS TRUE;

-- name: x_where_coalesce_cmp :many
-- expect: NN
SELECT u.email FROM users u WHERE COALESCE(u.email, '') <> '';

-- name: x_where_or_both :many
-- expect: NN
SELECT u.email FROM users u WHERE (u.email IS NOT NULL AND u.age > 1) OR (u.email IS NOT NULL AND u.bio IS NULL);

-- name: x_join_on_or :many
-- expect: NN
SELECT p.display_name FROM users u JOIN profiles p ON p.user_id = u.id AND p.display_name IS NOT NULL;

-- name: x_right_where_left :many
-- expect: NN ⊤
SELECT u.name, o.note FROM users u RIGHT JOIN orders o ON o.buyer_id = u.id WHERE u.id IS NOT NULL;
