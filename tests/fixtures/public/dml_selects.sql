-- queries of the DML suite (tables with triggers, domains, identity columns)

-- name: s01_get_user :many
-- expect: NN NN ⊤ ⊤ NN
SELECT id, name, email, bio, created_at FROM users WHERE id = :p1;

-- name: s02_users_left_profiles :many
-- expect: NN NN ⊤ ⊤
SELECT u.id, u.name, p.display_name, p.settings FROM users u LEFT JOIN profiles p ON p.user_id = u.id;

-- name: s03_users_join_profiles :many
-- expect: NN ⊤ NN
SELECT u.id, p.display_name, p.settings FROM users u JOIN profiles p ON p.user_id = u.id;

-- name: s04_display_name :many
-- expect: NN NN
SELECT u.id, coalesce(p.display_name, u.name) AS display
FROM users u LEFT JOIN profiles p ON p.user_id = u.id;

-- name: s05_where_not_null :many
-- expect: NN NN
SELECT id, email FROM users WHERE email IS NOT NULL;

-- name: s06_where_equality :many
-- expect: NN NN
SELECT id, age FROM users WHERE age = :p1;

-- name: s07_where_or :many
-- expect: NN ⊤ ⊤
SELECT id, email, bio FROM users WHERE email IS NOT NULL OR bio IS NOT NULL;

-- name: s08_group_count :many
-- expect: NN NN ⊤
SELECT author_id, count(*) AS n, max(published_at) AS last FROM posts GROUP BY author_id;

-- name: s09_plain_aggregates :many
-- expect: NN ⊤ ⊤
SELECT count(*) AS n, sum(views) AS total, max(id) AS max_id FROM posts;

-- name: s10_having :many
-- expect: NN NN
SELECT author_id, count(*) AS n FROM posts GROUP BY author_id HAVING count(*) > 1;

-- name: s11_window :many
-- expect: NN NN ⊤
SELECT id, row_number() OVER (ORDER BY id) AS rn, lag(title) OVER (ORDER BY id) AS prev FROM posts;

-- name: s12_scalar_count :many
-- expect: NN NN
SELECT u.id, (SELECT count(*) FROM posts p WHERE p.author_id = u.id) AS n_posts FROM users u;

-- name: s13_exists_column :many
-- expect: NN NN
SELECT u.id, EXISTS (SELECT 1 FROM sessions s WHERE s.user_id = u.id) AS online FROM users u;

-- name: s14_in_subquery :many
-- expect: NN NN
SELECT id, name FROM users WHERE id IN (SELECT author_id FROM posts);

-- name: s15_not_in :many
-- expect: NN
SELECT id FROM users WHERE id NOT IN (SELECT buyer_id FROM orders WHERE buyer_id IS NOT NULL);

-- name: s16_case_else :many
-- expect: NN NN
SELECT id, CASE WHEN published_at IS NULL THEN 'draft' ELSE 'live' END AS state FROM posts;

-- name: s17_case_no_else :many
-- expect: NN ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO posts (author_id, title, views) VALUES (1, 't', 11)
SELECT id, CASE WHEN views > 10 THEN 'hot' END AS hot FROM posts;

-- name: s18_nullif :many
-- expect: NN ⊤
SELECT id, nullif(body, '') AS body FROM posts;

-- name: s19_concat_nn :many
-- expect: NN NN
SELECT id, title || ' by ' || author_id AS label FROM posts;

-- name: s20_concat_nullable :many
-- expect: NN ⊤
SELECT id, title || body AS t FROM posts;

-- name: s21_full_join :many
-- expect: ⊤ ⊤
SELECT u.id AS uid, o.id AS oid FROM users u FULL JOIN orders o ON o.buyer_id = u.id;

-- name: s22_right_join :many
-- expect: ⊤ NN
SELECT u.name, o.id FROM users u RIGHT JOIN orders o ON o.buyer_id = u.id;

-- name: s23_union :many
-- expect: NN ⊤
SELECT id, email FROM users UNION SELECT id::bigint, note FROM orders;

-- name: s24_intersect :many
-- expect: NN
SELECT email FROM users INTERSECT SELECT note FROM orders WHERE note IS NOT NULL;

-- name: s25_except :many
-- expect: ⊤
SELECT email FROM users EXCEPT SELECT note FROM orders;

-- name: s26_cte_recent :many
-- expect: NN NN ⊤
WITH recent AS (SELECT * FROM posts WHERE published_at > now() - interval '7 days')
SELECT id, published_at, body FROM recent;

-- name: s27_view_active_users :many
-- expect: NN NN ⊤
SELECT id, bio, email FROM active_users;

-- name: s28_view_post_titles :many
-- expect: NN NN
SELECT id, body FROM post_titles;

-- name: s29_left_lateral :many
-- expect: NN ⊤
SELECT u.id, l.title
FROM users u LEFT JOIN LATERAL (
    SELECT title FROM posts p WHERE p.author_id = u.id ORDER BY id DESC LIMIT 1
) l ON true;

-- name: s30_cross_lateral_count :many
-- expect: NN NN
SELECT u.id, l.n
FROM users u CROSS JOIN LATERAL (SELECT count(*) AS n FROM posts p WHERE p.author_id = u.id) l;

-- name: s31_composite_field :many
-- expect: NN ⊤
SELECT id, (addr).city AS city FROM users;

-- name: s32_composite_all_set :many
-- expect: NN NN
SELECT id, (addr).street AS street FROM users WHERE addr IS NOT NULL;

-- name: s33_array :many
-- expect: NN ⊤ ⊤
SELECT id, tags[1] AS first_tag, array_length(tags, 1) AS n FROM posts;

-- name: s34_jsonb_text :many
-- expect: NN ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO profiles (user_id, settings) VALUES (1, '{"theme": "dark"}')
SELECT user_id, settings ->> 'theme' AS theme FROM profiles;

-- name: s35_greatest :many
-- expect: NN NN
SELECT id, greatest(created_at, updated_at) AS last FROM users;

-- name: s36_is_distinct :many
-- expect: NN
SELECT id FROM users WHERE email IS DISTINCT FROM :p1;

-- name: s37_between :many
-- expect: NN NN
-- witness: INSERT INTO users (id, name, age) VALUES (1, 'a', 30)
SELECT id, age FROM users WHERE age BETWEEN 18 AND 65;

-- name: s38_like :many
-- expect: NN NN
-- witness: INSERT INTO users (id, name, email) VALUES (1, 'a', 'x@example.com')
SELECT id, email FROM users WHERE email LIKE '%@example.com';

-- name: s39_any_param :many
-- expect: NN NN
SELECT id, name FROM users WHERE id = ANY(:p1);

-- name: s40_order_limit :many
-- expect: NN NN ⊤
SELECT id, title, published_at FROM posts ORDER BY published_at DESC NULLS LAST LIMIT 10;

-- name: s41_distinct_on :many
-- expect: NN NN NN
SELECT DISTINCT ON (author_id) author_id, id, title FROM posts ORDER BY author_id, id DESC;

-- name: s42_left_join_count :many
-- expect: NN NN
SELECT u.id, count(p.id) AS n FROM users u LEFT JOIN posts p ON p.author_id = u.id GROUP BY u.id;

-- name: s43_coalesce_sum :many
-- expect: NN NN
SELECT o.id, coalesce(sum(oi.qty), 0) AS items
FROM orders o LEFT JOIN order_items oi ON oi.order_id = o.id GROUP BY o.id;

-- name: s44_derived_table :many
-- expect: NN NN
SELECT t.author_id, t.n
FROM (SELECT author_id, count(*) AS n FROM posts GROUP BY author_id) t WHERE t.n > 2;

-- name: s45_correlated_scalar :many
-- expect: NN ⊤
SELECT p.id, (SELECT u.email FROM users u WHERE u.id = p.author_id) AS email FROM posts p;

-- name: s46_not_exists :many
-- expect: NN
SELECT u.id FROM users u WHERE NOT EXISTS (SELECT 1 FROM posts p WHERE p.author_id = u.id);

-- name: s47_left_join_matched :many
-- expect: NN ⊤
SELECT u.id, p.display_name
FROM users u LEFT JOIN profiles p ON p.user_id = u.id WHERE p.user_id IS NOT NULL;

-- name: s48_left_anti_join :many
-- expect: NN NUL
SELECT u.id, p.settings
FROM users u LEFT JOIN profiles p ON p.user_id = u.id WHERE p.user_id IS NULL;

-- name: s49_left_join_strict_where :many
-- expect: NN NN
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO profiles (user_id, display_name) VALUES (1, 'x')
SELECT u.id, p.settings
FROM users u LEFT JOIN profiles p ON p.user_id = u.id WHERE p.display_name = 'x';

-- name: s50_three_way :many
-- expect: NN NN ⊤
SELECT c.id, p.title, u.name
FROM comments c JOIN posts p ON p.id = c.post_id LEFT JOIN users u ON u.id = c.author_id;

-- name: s51_join_nullable_fk :many
-- expect: NN NN
SELECT c.id, u.name FROM comments c JOIN users u ON u.id = c.author_id;

-- name: s52_count_distinct :many
-- expect: NN
SELECT count(DISTINCT author_id) AS authors FROM posts;

-- name: s53_string_agg :many
-- expect: NN NN
SELECT author_id, string_agg(title, ', ') AS titles FROM posts GROUP BY author_id;

-- name: s54_param_only :many
-- expect: ⊤
SELECT :p1::int AS x;

-- name: s55_literals :many
-- expect: NN NUL NN
SELECT 1 AS one, NULL AS nothing, 'a' AS s;

-- name: s56_now :many
-- expect: NN NN
SELECT now() AS ts, current_date AS d;

-- name: s57_cast :many
-- expect: NN ⊤
SELECT id::text AS sid, age::text AS sage FROM users;

-- name: s58_arith :many
-- expect: NN ⊤ NN
SELECT users.id, age + 1 AS next_age, views * 2 AS v FROM users, posts WHERE posts.author_id = users.id;

-- name: s59_bool_expr :many
-- expect: NN ⊤
SELECT id, age > 18 AS adult FROM users;

-- name: s60_bool_coalesce :many
-- expect: NN NN
SELECT id, coalesce(age > 18, false) AS adult FROM users;

-- name: s61_in_list_null :many
-- expect: NN ⊤
SELECT id, age IN (1, 2, NULL) AS x FROM users;

-- name: s62_is_true :many
-- expect: NN NN
SELECT id, (age > 18) IS TRUE AS adult FROM users;

-- name: s63_case_exists :many
-- expect: NN NN
SELECT p.id, CASE WHEN EXISTS (SELECT 1 FROM comments c WHERE c.post_id = p.id) THEN 'commented' ELSE 'quiet' END AS state
FROM posts p;

-- name: s64_union_all_null :many
-- expect: NN ⊤
SELECT id, NULL::text AS note FROM users UNION ALL SELECT id, note FROM orders;

-- name: s65_cte_twice :many
-- expect: NN ⊤
WITH t AS (SELECT id, email FROM users) SELECT a.id, b.email FROM t a JOIN t b ON a.id = b.id;

-- name: s66_cte_narrowed :many
-- expect: NN NN ⊤
WITH verified AS (SELECT id, email FROM users WHERE email IS NOT NULL)
SELECT v.id, v.email, p.display_name FROM verified v LEFT JOIN profiles p ON p.user_id = v.id;

-- name: s67_where_scalar_subquery :many
-- expect: NN NN
SELECT id, title FROM posts WHERE author_id = (SELECT id FROM users WHERE email = :p1);

-- name: s68_group_expression :many
-- expect: NN NN
SELECT date_trunc('day', created_at) AS day, count(*) AS n FROM users GROUP BY 1;

-- name: s69_having_not_null :many
-- expect: NN NN
SELECT status, sum(total) AS s FROM orders GROUP BY status HAVING sum(total) IS NOT NULL;

-- name: s70_window_count :many
-- expect: NN NN NN
SELECT id, author_id, count(*) OVER (PARTITION BY author_id) AS n FROM posts;

-- name: s71_coalesce_chain :many
-- expect: NN NN
SELECT user_id, coalesce(display_name, avatar_url, 'anon') AS label FROM profiles;

-- name: s72_jsonb_path :many
-- expect: NN ⊤
SELECT user_id, settings -> 'a' AS a FROM profiles;

-- name: s73_line_total :many
-- expect: NN ⊤
SELECT oi.order_id, oi.qty * oi.price AS line FROM order_items oi;

-- name: s74_line_total_fallback :many
-- expect: NN NN
SELECT oi.order_id, oi.qty * coalesce(oi.price, p.price, 0) AS line
FROM order_items oi JOIN products p ON p.id = oi.product_id;

-- name: s75_first_post :many
-- expect: NN ⊤
SELECT u.id, (SELECT title FROM posts p WHERE p.author_id = u.id ORDER BY id LIMIT 1) AS first_post
FROM users u;

-- name: s76_partitioned :many
-- expect: NN NN ⊤
-- witness: INSERT INTO events (kind, at, data) VALUES ('k', now(), NULL), ('k', now(), '{}')
SELECT id, kind, data FROM events WHERE at > now() - interval '1 day';

-- name: s77_domain_table :many
-- expect: NN ⊤ ⊤
-- witness: INSERT INTO tags (label) VALUES ((SELECT label FROM tags WHERE false))
SELECT id, label, color FROM tags;

-- name: s78_enum_filter :many
-- expect: NN NN
SELECT id, mood FROM users WHERE mood = 'happy';

-- name: s79_self_join :many
-- expect: NN ⊤
SELECT c.id, parent.content FROM comments c LEFT JOIN comments parent ON parent.id = c.parent_id;

-- name: s80_intersect_ids :many
-- expect: NN
SELECT user_id FROM sessions INTERSECT SELECT id FROM users;

-- name: s81_left_join_on_extra :many
-- expect: NN ⊤
SELECT o.id, u.email FROM orders o LEFT JOIN users u ON u.id = o.buyer_id AND u.email IS NOT NULL;

-- name: s82_any_subquery :many
-- expect: NN
SELECT id FROM products WHERE price > ANY (SELECT price FROM products WHERE stock > 0);

-- name: s83_case_coalesce :many
-- expect: NN NN
SELECT id, CASE WHEN email IS NULL THEN name ELSE email END AS contact FROM users;

-- name: s84_nested_cte :many
-- expect: NN NN
WITH a AS (SELECT id, age FROM users WHERE age IS NOT NULL),
     b AS (SELECT id, age * 2 AS dbl FROM a)
SELECT id, dbl FROM b;

-- name: s85_exists_and :many
-- expect: NN NN
SELECT u.id, u.email FROM users u
WHERE u.email IS NOT NULL AND EXISTS (SELECT 1 FROM orders o WHERE o.buyer_id = u.id);

-- name: s86_not_valid_not_null :many
-- expect: NN ⊤
-- requires: pg18
SELECT id, code FROM legacy;

-- name: s87_comma_join_using_star :many
-- expect: NN NN ⊤ NN NN NN ⊤ NN ⊤ NN NN ⊤ NN ⊤
-- note: bypassed: sqlglot resolves USING (k) of FROM x, a JOIN b USING (k) against x (prepare.py, using_after_comma)
SELECT * FROM counters k, comments c1 JOIN comments c2 USING (parent_id);

-- name: s88_alias_equals_column :many
-- expect: ⊤ NN
SELECT note, note.name FROM orders, users note WHERE note.id = orders.buyer_id;
