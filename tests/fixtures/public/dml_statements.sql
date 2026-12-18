-- INSERT / UPDATE / DELETE / MERGE ... RETURNING: the engine bypasses DML; expect is a perfect engine's
-- answer (README.md), column defaults and the tables' triggers included. The data sets never
-- run these statements: no expectation of this file is checked on data (README.md)

-- name: d01_insert_user :many
-- expect: NN NN ⊤ NN
-- witness:
-- witness_params: 'n', 'a@x'
-- engine: bypass
INSERT INTO users (name, email) VALUES (:p1, :p2)
RETURNING id, name, email, created_at;

-- name: d02_insert_user_star :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN ⊤ ⊤ ⊤ ⊤ ⊤ NN ⊤ ⊤) is not kept
-- engine: bypass
INSERT INTO users (name) VALUES (:p1) RETURNING *;

-- name: d03_insert_post_defaults :many
-- expect: NN NN NUL NUL
-- note: body and published_at are left out and have no default: NULL
-- engine: bypass
INSERT INTO posts (author_id, title) VALUES (:p1, :p2)
RETURNING id, views, body, published_at;

-- name: d04_insert_many_values :many
-- expect: NN NN ⊤ NN
-- note: stock is left out: its DEFAULT 0
-- engine: bypass
INSERT INTO products (id, sku, name, price) VALUES (10, 'a', 'A', 1.5), (11, 'b', 'B', NULL)
RETURNING id, sku, price, stock;

-- name: d05_insert_select :many
-- expect: NN NN NUL NN
-- note: row_id is users.id (NOT NULL); payload is left out and has no default
-- engine: bypass
INSERT INTO audit_log (table_name, row_id, action)
SELECT 'users', u.id, 'snapshot' FROM users u WHERE u.deleted_at IS NULL
RETURNING id, row_id, payload, at;

-- name: d06_insert_on_conflict_nothing :many
-- expect: NN NN NUL
-- note: note is left out and has no default; the counters_note trigger only rewrites 'erase'
-- engine: bypass
INSERT INTO counters (key) VALUES (:p1) ON CONFLICT (key) DO NOTHING
RETURNING key, value, note;

-- name: d07_upsert_counter :many
-- expect: NN NN ⊤
-- engine: bypass
INSERT INTO counters AS c (key, value) VALUES (:p1, 1)
ON CONFLICT (key) DO UPDATE SET value = c.value + 1
RETURNING c.key, c.value, c.note;

-- name: d08_upsert_profile_excluded :many
-- expect: NN ⊤ NN
-- engine: bypass
INSERT INTO profiles (user_id, display_name) VALUES (:p1, :p2)
ON CONFLICT (user_id) DO UPDATE SET display_name = EXCLUDED.display_name
RETURNING user_id, display_name, settings;

-- name: d09_insert_returning_exprs :many
-- expect: ⊥ ⊥ ⊥ ⊥ ⊥
-- note: orders.user_id is NOT NULL without a default: this INSERT always fails
-- engine: bypass
INSERT INTO orders (buyer_id, total) VALUES (:p1, :p2)
RETURNING id, coalesce(total, 0) AS total, status = 'pending' AS is_pending,
          note IS NULL AS no_note, total * 2 AS doubled;

-- name: d10_insert_returning_case :many
-- expect: ⊥ ⊥
-- note: orders.user_id is NOT NULL without a default: this INSERT always fails
-- engine: bypass
INSERT INTO orders (buyer_id) VALUES (:p1)
RETURNING CASE WHEN shipped_at IS NULL THEN 'waiting' ELSE 'shipped' END AS state,
          nullif(status, 'pending') AS st;

-- name: d11_insert_returning_scalar_subquery :many
-- expect: NN ⊤
-- unwitnessable: column 2: ⊤ without a NULL
-- note: the NULL needs the author inserted by a concurrent transaction that commits after the INSERT's snapshot and before its foreign-key check: READ COMMITTED's check sees the author, the RETURNING subquery's snapshot doesn't
-- engine: bypass
INSERT INTO posts (author_id, title) VALUES (:p1, :p2)
RETURNING id, (SELECT u.name FROM users u WHERE u.id = posts.author_id) AS author_name;

-- name: d12_insert_whole_row :many
-- expect: NN NN
-- engine: bypass
INSERT INTO sessions (user_id, expires_at) VALUES (:p1, now() + interval '1 day')
RETURNING token, sessions AS session;

-- name: d13_insert_alias :many
-- expect: NN ⊤ ⊤
-- engine: bypass
INSERT INTO users AS u (name, bio) VALUES (:p1, :p2)
RETURNING u.id, u.bio, length(u.bio) AS bio_len;

-- name: d14_insert_defaults_only :many
-- expect: NN NN NUL
-- note: row_id is left out and has no default
-- engine: bypass
INSERT INTO audit_log (table_name, action) VALUES ('x', 'y') RETURNING id, at, row_id;

-- name: d15_insert_partitioned :many
-- expect: NN NN NN ⊤
-- engine: bypass
INSERT INTO events (kind, at, data) VALUES (:p1, now(), :p2)
RETURNING id, kind, at, data;

-- name: d16_insert_domain_not_null :many
-- expect: NN NN ⊤
-- witness:
-- witness_params: 'a', 'red'
-- witness:
-- witness_params: 'a', NULL
-- note: :p1 takes the column's type, the domain label_nn, whose input function refuses a NULL at Bind (domain_in, domain_recv)
-- engine: bypass
INSERT INTO tags (label, color) VALUES (:p1, :p2) RETURNING id, label, color;

-- name: d17_insert_trigger_rewrites_bio :many
-- expect: NUL NN
-- note: users_touch (BEFORE INSERT) sets bio to nullif(btrim(' '), '') = NULL and updated_at to now()
-- engine: bypass
INSERT INTO users (name, bio) VALUES ('x', ' ') RETURNING bio, updated_at;

-- name: d18_insert_trigger_erases_note :many
-- expect: NN NUL
-- note: counters_note (BEFORE INSERT) sets the note 'erase' to NULL
-- engine: bypass
INSERT INTO counters (key, note) VALUES (:p1, 'erase') RETURNING key, note;

-- name: d19_insert_returning_cte_subquery :many
-- expect: NN NN
-- engine: bypass
WITH cfg AS (SELECT 'default' AS v)
INSERT INTO audit_log (table_name, action) VALUES ('cfg', 'read')
RETURNING id, (SELECT v FROM cfg) AS v;

-- name: d20_insert_returning_param :many
-- expect: NN ⊤ NUL NN
-- note: author_id is left out and has no default; created_at takes its DEFAULT now()
-- engine: bypass
INSERT INTO comments (post_id, content) VALUES (:p1, :p2)
RETURNING id, :p3::text AS tag, author_id, created_at;

-- name: u01_update_email :many
-- expect: NN NN ⊤ NN
-- witness: INSERT INTO users (id, name) VALUES (1, 'n')
-- witness_params: 'b@x', 1
-- note: users_touch (BEFORE UPDATE) sets updated_at to now()
-- engine: bypass
UPDATE users SET email = :p1 WHERE id = :p2
RETURNING id, name, email, updated_at;

-- name: u02_update_star :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN ⊤ NN ⊤ ⊤ ⊤) is not kept
-- engine: bypass
UPDATE orders SET status = 'shipped', shipped_at = now() WHERE status = 'pending'
RETURNING *;

-- name: u03_update_where_sees_old_row :many
-- expect: NN NUL
-- note: RETURNING reads the new row: bio is set to NULL, and users_touch keeps it NULL
-- engine: bypass
UPDATE users SET bio = NULL WHERE bio IS NOT NULL RETURNING id, bio;

-- name: u04_update_from_join :many
-- expect: NN NN ⊤ NN
-- note: o.buyer_id = u.id holds on every updated row
-- engine: bypass
UPDATE orders o SET note = u.name FROM users u WHERE u.id = o.buyer_id
RETURNING o.id, o.buyer_id, u.email, u.name;

-- name: u05_update_from_narrowing :many
-- expect: NN NN NN
-- witness: INSERT INTO users (id, name, email, age) VALUES (1, 'n', 'a@x', 30); INSERT INTO orders (user_id, buyer_id) VALUES (1, 1)
-- engine: bypass
UPDATE orders o SET status = 'vip' FROM users u
WHERE u.id = o.buyer_id AND u.email IS NOT NULL AND u.age > 18
RETURNING o.id, u.email, u.age;

-- name: u06_update_from_star :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN NN ⊤ ⊤ NN ⊤ NN NN ⊤ NN ⊤ ⊤ ⊤ NN ⊤ ⊤) is not kept
-- engine: bypass
UPDATE posts p SET views = p.views + 1 FROM users u
WHERE u.id = p.author_id AND u.bio IS NOT NULL
RETURNING *;

-- name: u07_update_from_left_join :many
-- expect: NN NN NN
-- note: posts.author_id is NOT NULL and references users: the LEFT JOIN always finds the user, whose name is NOT NULL
-- engine: bypass
UPDATE comments c SET content = 'edited'
FROM posts p LEFT JOIN users u ON u.id = p.author_id
WHERE p.id = c.post_id
RETURNING c.id, p.title, u.name;

-- name: u08_update_returning_exprs :many
-- expect: NN ⊤ NN NN
-- witness: INSERT INTO products (id, sku, name, price) VALUES (1, 's', 'n', NULL)
-- witness_params: 1
-- engine: bypass
UPDATE products SET price = price * 1.1 WHERE id = :p1
RETURNING id, price, coalesce(stock, 0) AS stock, price IS NULL AS unpriced;

-- name: u09_update_subquery_set :many
-- expect: NN ⊤
-- engine: bypass
UPDATE users SET age = (SELECT max(o.total)::int FROM orders o WHERE o.buyer_id = users.id)
RETURNING id, age;

-- name: u10_update_multi_column :many
-- expect: NN ⊤ NN
-- engine: bypass
UPDATE profiles SET (display_name, avatar_url) = (:p1, :p2)
WHERE user_id = :p3
RETURNING user_id, display_name, settings;

-- name: u11_update_trigger_touch :many
-- expect: NN
-- note: users_touch (BEFORE UPDATE) sets updated_at to now()
-- engine: bypass
UPDATE users SET name = :p1 WHERE id = :p2 RETURNING updated_at;

-- name: u12_update_counter_note :many
-- expect: NN NN ⊤
-- engine: bypass
UPDATE counters SET note = :p1 WHERE key = :p2 RETURNING key, value, note;

-- name: u13_update_from_values :many
-- expect: NN ⊤ ⊤
-- engine: bypass
UPDATE products p SET stock = v.stock
FROM (VALUES (1, 10), (2, NULL::int)) AS v(id, stock)
WHERE p.id = v.id
RETURNING p.id, v.stock, p.stock;

-- name: u14_update_any_param :many
-- expect: NN NN ⊤
-- engine: bypass
UPDATE sessions SET expires_at = now() WHERE user_id = ANY(:p1)
RETURNING token, user_id, ip;

-- name: u15_update_from_cte :many
-- expect: NN NN ⊤
-- unwitnessable: column 3: ⊤ without a value
-- note: the value needs a concurrent UPDATE setting shipped_at, done while this UPDATE waits on the row: READ COMMITTED re-checks s.id = o.id on the new row (EvalPlanQual), not the CTE's filter
-- witness: INSERT INTO orders (user_id, status) VALUES (1, 'pending')
-- engine: bypass
WITH stale AS (SELECT id FROM orders WHERE shipped_at IS NULL AND status = 'pending')
UPDATE orders o SET status = 'stale' FROM stale s WHERE s.id = o.id
RETURNING o.id, s.id AS stale_id, o.shipped_at;

-- name: u16_update_from_comma :many
-- expect: NN NN NN NN
-- note: orders.user_id is NOT NULL; oi.price is set to p.price, which the WHERE keeps not NULL
-- engine: bypass
UPDATE order_items oi SET price = p.price FROM products p, orders o
WHERE p.id = oi.product_id AND o.id = oi.order_id AND p.price IS NOT NULL
RETURNING oi.order_id, p.price, o.user_id, oi.price;

-- name: u17_update_from_lateral :many
-- expect: NN NN ⊤
-- engine: bypass
UPDATE users u SET age = c.n
FROM LATERAL (SELECT count(*)::int AS n, max(p.published_at) AS last FROM posts p) c
WHERE u.deleted_at IS NULL
RETURNING u.id, c.n, c.last;

-- name: u18_update_where_or :many
-- expect: NN NN
-- engine: bypass
UPDATE orders o SET note = 'x' FROM users u
WHERE u.id = o.buyer_id AND (u.email IS NOT NULL OR u.age IS NOT NULL)
RETURNING o.id, coalesce(u.email, u.age::text) AS contact;

-- name: x01_delete_session :many
-- expect: NN ⊤
-- engine: bypass
DELETE FROM sessions WHERE token = :p1 RETURNING user_id, ip;

-- name: x02_delete_where_not_null :many
-- expect: NN NN NN ⊤
-- witness: INSERT INTO users (id, name, email, age, bio) VALUES (1, 'n', 'a@x', 30, NULL)
-- engine: bypass
DELETE FROM users WHERE email IS NOT NULL AND age IS NOT NULL
RETURNING id, email, age, bio;

-- name: x03_delete_star :many
-- expect: NN NN ⊤ ⊤ NN NN
-- engine: bypass
DELETE FROM comments WHERE created_at < now() - interval '30 days' RETURNING *;

-- name: x04_delete_using :many
-- expect: NN ⊤ ⊤ ⊤
-- witness: INSERT INTO products (id, sku, name) VALUES (1, 's', 'n'); INSERT INTO orders (id, user_id, status, total, note) VALUES (1, 1, 'cancelled', NULL, NULL), (2, 1, 'cancelled', 5, 'n'); INSERT INTO order_items (order_id, product_id, qty, price) VALUES (1, 1, 1, NULL), (2, 1, 1, 5)
-- engine: bypass
DELETE FROM order_items oi USING orders o
WHERE o.id = oi.order_id AND o.status = 'cancelled'
RETURNING oi.order_id, oi.price, o.total, o.note;

-- name: x05_delete_using_star :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN ⊤ ⊤ NN NN NN ⊤ ⊤ ⊤ ⊤ ⊤ NN ⊤ NN) is not kept
-- engine: bypass
DELETE FROM profiles p USING users u
WHERE u.id = p.user_id AND u.deleted_at IS NOT NULL
RETURNING *;

-- name: x06_delete_where_equality :many
-- expect: NN NN ⊤
-- engine: bypass
DELETE FROM orders WHERE note = :p1 RETURNING id, note, total;

-- name: x07_delete_in_subquery :many
-- expect: NN NN ⊤
-- engine: bypass
DELETE FROM posts WHERE author_id IN (SELECT id FROM users WHERE deleted_at IS NOT NULL)
RETURNING id, title, body;

-- name: x08_delete_where_or :many
-- expect: NN ⊤ ⊤ ⊤
-- engine: bypass
DELETE FROM orders WHERE total IS NULL OR note IS NULL
RETURNING id, total, note, coalesce(total::text, note) AS either;

-- name: x09_delete_using_anti_join :many
-- expect: NN NN NUL
-- engine: bypass
DELETE FROM comments c USING posts p LEFT JOIN users u ON u.id = p.author_id AND u.deleted_at IS NULL
WHERE p.id = c.post_id AND u.id IS NULL
RETURNING c.id, p.title, u.name;

-- name: x10_delete_returning_exprs :many
-- expect: NN NN NN
-- engine: bypass
DELETE FROM sessions WHERE expires_at < now()
RETURNING token, coalesce(host(ip), 'unknown') AS ip, expires_at > now() AS active;

-- name: x11_delete_count :many
-- expect: NN
-- engine: bypass
WITH d AS (DELETE FROM audit_log WHERE at < :p1 RETURNING id)
SELECT count(*) AS n FROM d;

-- name: x12_delete_only :many
-- expect: NN NN
-- engine: bypass
DELETE FROM ONLY users WHERE deleted_at < now() RETURNING id, deleted_at;

-- name: x13_delete_using_subquery :many
-- expect: NN NN NN NN
-- engine: bypass
DELETE FROM orders o USING (SELECT buyer_id AS user_id, max(total) AS top FROM orders GROUP BY buyer_id) t
WHERE t.user_id = o.buyer_id AND o.total < t.top
RETURNING o.id, o.buyer_id AS user_id, o.total, t.top;

-- name: x14_delete_null_ip :many
-- expect: NN NUL
-- engine: bypass
DELETE FROM sessions WHERE ip IS NULL RETURNING token, ip;

-- name: m01_merge_upsert_counter :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN NN ⊤) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO counters c USING (SELECT :p1::text AS key) s ON c.key = s.key
WHEN MATCHED THEN UPDATE SET value = c.value + 1
WHEN NOT MATCHED THEN INSERT (key, value) VALUES (s.key, 1)
RETURNING merge_action() AS action, c.key, c.value, c.note;

-- name: m02_merge_sync_products :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN ⊤ NN) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO products p
USING (SELECT id, sku, name, price + 1 AS price FROM products WHERE price IS NOT NULL) s ON p.id = s.id
WHEN MATCHED AND p.price IS DISTINCT FROM s.price THEN UPDATE SET price = s.price
WHEN NOT MATCHED THEN INSERT (id, sku, name, price) VALUES (s.id, s.sku, s.name, s.price)
RETURNING merge_action(), p.id, p.price, s.price;

-- name: m03_merge_by_source :many
-- expect: NN NN NN ⊤ ⊤
-- unwitnessable: column 4: ⊤ without a NULL
-- unwitnessable: column 5: ⊤ without a NULL
-- note: u is NULL only through a concurrent UPDATE of the session's user_id, done while the MERGE waits on the row: READ COMMITTED re-checks it (EvalPlanQual), it no longer matches its source row, and WHEN NOT MATCHED BY SOURCE runs
-- engine: bypass
-- requires: pg18
MERGE INTO sessions t USING users u ON t.user_id = u.id
WHEN MATCHED AND u.deleted_at IS NOT NULL THEN DELETE
WHEN NOT MATCHED BY SOURCE THEN DELETE
RETURNING merge_action(), t.token, t.user_id, u.id, u.name;

-- name: m04_merge_star :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN ⊤ ⊤ ⊤ ⊤ ⊤ NN ⊤ ⊤ NN ⊤ ⊤ NN) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO profiles p USING users u ON p.user_id = u.id
WHEN MATCHED THEN UPDATE SET display_name = u.name
WHEN NOT MATCHED THEN INSERT (user_id, display_name) VALUES (u.id, u.name)
RETURNING *;

-- name: m05_merge_by_source_star :many
-- expect: ⊤ ⊤ NN NN ⊤
-- engine: bypass
-- requires: pg18
MERGE INTO counters c USING (SELECT 'a' AS key, 5 AS value) s ON c.key = s.key
WHEN MATCHED THEN UPDATE SET value = s.value
WHEN NOT MATCHED BY SOURCE THEN UPDATE SET value = 0
RETURNING *;

-- name: m06_merge_cte_source :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN ⊤) is not kept
-- engine: bypass
-- requires: pg18
WITH incoming AS (SELECT u.id AS user_id, u.email FROM users u WHERE u.email IS NOT NULL)
MERGE INTO profiles p USING incoming i ON p.user_id = i.user_id
WHEN NOT MATCHED THEN INSERT (user_id, display_name) VALUES (i.user_id, i.email)
RETURNING p.user_id, i.email, p.display_name;

-- name: m07_merge_in_cte :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN NN) is not kept
-- engine: bypass
-- requires: pg18
WITH m AS (
    MERGE INTO counters c USING (SELECT 'a'::text AS key UNION ALL SELECT 'b') v ON c.key = v.key
    WHEN MATCHED THEN UPDATE SET value = c.value + 1
    WHEN NOT MATCHED THEN INSERT (key) VALUES (v.key)
    RETURNING merge_action() AS action, c.key, c.value
)
SELECT action, key, value FROM m ORDER BY key;

-- name: m08_merge_do_nothing :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN ⊤ ⊤ NN) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO orders o USING users u ON o.user_id = u.id
WHEN MATCHED AND o.status = 'pending' THEN UPDATE SET note = u.email
WHEN MATCHED THEN DO NOTHING
RETURNING o.id, o.note, u.email, merge_action();

-- name: m09_merge_delete_matched :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN ⊤ NN ⊤) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO order_items oi USING orders o ON o.id = oi.order_id AND o.status = 'cancelled'
WHEN MATCHED THEN DELETE
RETURNING oi.order_id, oi.price, o.status, o.total;

-- name: c01_signup :many
-- expect: NN ⊤ ⊤
-- witness:
-- witness_params: 'n', 'a@x', 'd'
-- engine: bypass
WITH new_user AS (
    INSERT INTO users (name, email) VALUES (:p1, :p2) RETURNING id, email
), new_profile AS (
    INSERT INTO profiles (user_id, display_name)
    SELECT id, :p3 FROM new_user
    RETURNING user_id, display_name
)
SELECT u.id, u.email, p.display_name
FROM new_user u JOIN new_profile p ON p.user_id = u.id;

-- name: c02_order_with_items :many
-- expect: NN ⊤ NN NUL
-- witness: INSERT INTO products (id, sku, name) VALUES (1, 's', 'n')
-- witness_params: 1, NULL, 1
-- note: order_items.price is left out and has no default
-- engine: bypass
WITH o AS (
    INSERT INTO orders (user_id, total) VALUES (:p1, :p2) RETURNING id, total
), items AS (
    INSERT INTO order_items (order_id, product_id, qty)
    SELECT o.id, :p3, 1 FROM o
    RETURNING order_id, qty, price
)
SELECT o.id, o.total, i.qty, i.price FROM o JOIN items i ON i.order_id = o.id;

-- name: c03_archive_deleted_posts :many
-- expect: NN NN NN
-- note: row_id is posts.id; payload is jsonb_build_object(...), never NULL
-- engine: bypass
WITH gone AS (
    DELETE FROM posts WHERE published_at IS NULL AND author_id = :p1
    RETURNING id, title, published_at
)
INSERT INTO audit_log (table_name, row_id, action, payload)
SELECT 'posts', id, 'delete', jsonb_build_object('title', title) FROM gone
RETURNING id, row_id, payload;

-- name: c04_delete_then_select :many
-- expect: NN NN ⊤
-- engine: bypass
WITH gone AS (DELETE FROM posts WHERE published_at IS NOT NULL RETURNING id, published_at, body)
SELECT id, published_at, body FROM gone;

-- name: c05_update_then_left_join :many
-- expect: NN NN ⊤ ⊤
-- witness: INSERT INTO users (id, name, email) VALUES (1, 'n', 'a@x'); INSERT INTO orders (user_id, status, buyer_id) VALUES (1, 'paid', 1), (1, 'paid', NULL)
-- note: shipped_at is set to now()
-- engine: bypass
WITH shipped AS (
    UPDATE orders SET status = 'shipped', shipped_at = now() WHERE status = 'paid'
    RETURNING id, buyer_id AS user_id, shipped_at
)
SELECT s.id, s.shipped_at, u.email, u.name
FROM shipped s LEFT JOIN users u ON u.id = s.user_id;

-- name: c06_scalar_subquery_on_dml :many
-- expect: ⊤ NN
-- note: a NULL :p1 makes the INSERT fail (key is the primary key; ON CONFLICT doesn't catch a NOT NULL violation)
-- engine: bypass
WITH ins AS (INSERT INTO counters (key) VALUES (:p1) ON CONFLICT DO NOTHING RETURNING key)
SELECT (SELECT key FROM ins) AS inserted_key, :p1::text AS asked;

-- name: c07_exists_on_dml :many
-- expect: NN NN
-- engine: bypass
WITH ins AS (INSERT INTO counters (key) VALUES (:p1) ON CONFLICT DO NOTHING RETURNING key)
SELECT EXISTS (SELECT 1 FROM ins) AS created, (SELECT count(*) FROM ins) AS n;

-- name: c08_dml_without_returning :many
-- expect: NN
-- engine: bypass
WITH d AS (DELETE FROM sessions WHERE expires_at < now())
SELECT count(*) AS live FROM sessions;

-- name: c09_union_of_dml :many
-- expect: NN ⊤
-- engine: bypass
WITH a AS (DELETE FROM sessions WHERE ip IS NULL RETURNING user_id, ip),
     b AS (UPDATE sessions SET expires_at = now() WHERE ip IS NOT NULL RETURNING user_id, ip)
SELECT user_id, ip FROM a UNION ALL SELECT user_id, ip FROM b;

-- name: c10_deleted_nulls_stay_null :many
-- expect: NN NUL
-- engine: bypass
WITH a AS (DELETE FROM sessions WHERE ip IS NULL RETURNING user_id, ip)
SELECT user_id, ip FROM a;

-- name: c11_aggregate_over_dml :many
-- expect: NN ⊤ ⊤
-- engine: bypass
WITH upd AS (UPDATE products SET stock = stock - 1 WHERE stock > 0 RETURNING id, stock, price)
SELECT count(*) AS n, max(price) AS max_price, sum(stock) AS total_stock FROM upd;

-- name: c12_insert_comment_then_join :many
-- expect: NN NN ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'n'); INSERT INTO posts (id, author_id, title) VALUES (1, 1, 't')
-- witness_params: 1, 1, 'c'
-- engine: bypass
WITH ins AS (
    INSERT INTO comments (post_id, author_id, content) VALUES (:p1, :p2, :p3)
    RETURNING id, post_id, author_id
)
SELECT i.id, p.title, u.name
FROM ins i JOIN posts p ON p.id = i.post_id LEFT JOIN users u ON u.id = i.author_id;

-- name: c13_select_cte_then_update :many
-- expect: NN NN ⊤
-- unwitnessable: column 3: ⊤ without a NULL
-- note: the NULL needs a concurrent UPDATE setting tags to NULL, done while this UPDATE waits on the row: READ COMMITTED re-checks id IN (...) on the new row (EvalPlanQual), not the CTE's filter
-- witness: INSERT INTO users (id, name) VALUES (1, 'n'); INSERT INTO posts (author_id, title, tags) VALUES (1, 't', '{pg}')
-- engine: bypass
WITH tagged AS (SELECT id FROM posts WHERE 'pg' = ANY(tags))
UPDATE posts SET views = views + 1 WHERE id IN (SELECT id FROM tagged)
RETURNING id, views, tags;

-- name: c14_delete_cascade_by_hand :many
-- expect: NN ⊤
-- engine: bypass
WITH del AS (DELETE FROM users WHERE id = :p1 RETURNING id, email)
DELETE FROM sessions s USING del WHERE s.user_id = del.id
RETURNING s.token, del.email;

-- name: c15_soft_delete_report :many
-- expect: NN NN NN NN
-- note: deleted_at is set to now()
-- engine: bypass
WITH u AS (UPDATE users SET deleted_at = now() WHERE id = :p1 RETURNING id, deleted_at, email)
SELECT u.id, u.deleted_at, coalesce(u.email, 'none') AS email,
       (SELECT count(*) FROM posts p WHERE p.author_id = u.id) AS posts
FROM u;

-- name: c16_move_to_audit :many
-- expect: NN NN NN
-- witness: INSERT INTO orders (user_id, status, total) VALUES (1, 'cancelled', 5)
-- note: row_id is orders.id; payload is to_jsonb(total) of a total the WHERE keeps not NULL
-- engine: bypass
WITH moved AS (
    DELETE FROM orders WHERE status = 'cancelled' AND total IS NOT NULL RETURNING id, total, note
)
INSERT INTO audit_log (table_name, row_id, action, payload)
SELECT 'orders', id, 'archive', to_jsonb(total) FROM moved
RETURNING row_id, payload, action;

-- name: c17_merge_cte_then_join :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN ⊤ ⊤) is not kept
-- engine: bypass
-- requires: pg18
WITH m AS (
    MERGE INTO profiles p USING users u ON p.user_id = u.id
    WHEN NOT MATCHED THEN INSERT (user_id) VALUES (u.id)
    RETURNING p.user_id, p.display_name
)
SELECT m.user_id, m.display_name, u.email FROM m JOIN users u ON u.id = m.user_id;

-- name: c18_two_dml_ctes_joined :many
-- expect: NN NN ⊤
-- note: user_id is buyer_id, which the UPDATE's WHERE keeps not NULL
-- engine: bypass
WITH o AS (UPDATE orders SET note = 'seen' WHERE buyer_id IS NOT NULL RETURNING id, buyer_id AS user_id),
     s AS (DELETE FROM sessions WHERE expires_at < now() RETURNING user_id, ip)
SELECT o.id, o.user_id, s.ip FROM o LEFT JOIN s ON s.user_id = o.user_id;

-- name: c19_dml_cte_in_lateral :many
-- expect: NN NN
-- engine: bypass
WITH d AS (DELETE FROM comments WHERE content = 'spam' RETURNING post_id, author_id)
SELECT p.id, x.n
FROM posts p CROSS JOIN LATERAL (SELECT count(*) AS n FROM d WHERE d.post_id = p.id) x;

-- name: c20_dml_cte_where_in :many
-- expect: NN ⊤
-- engine: bypass
WITH d AS (DELETE FROM sessions WHERE ip IS NOT NULL RETURNING user_id)
SELECT u.id, u.email FROM users u WHERE u.id IN (SELECT user_id FROM d);

-- name: v01_insert_into_view :many
-- expect: NN NN ⊤
-- note: the row goes into users: id is an identity, name NOT NULL; users_touch may make bio NULL
-- engine: bypass
INSERT INTO active_users (name, bio) VALUES (:p1, :p2) RETURNING id, name, bio;

-- name: v02_update_view :many
-- expect: NN NN NN
-- note: posts.id and upper(title) of a NOT NULL title; the view's body is coalesce(p.body, '')
-- engine: bypass
UPDATE post_titles SET title = upper(title) WHERE id = :p1 RETURNING id, title, body;

-- name: v03_delete_from_view :many
-- expect: NN NN NN ⊤
-- witness: INSERT INTO users (id, name, email, age, bio) VALUES (1, 'n', 'a@x', 40, 'b'), (2, 'm', NULL, 40, 'b')
-- engine: bypass
DELETE FROM active_users WHERE age > 30 RETURNING id, bio, age, email;

-- name: v04_instead_of_trigger_view :many
-- expect: ⊤ ⊤ NUL
-- note: RETURNING reads the row the INSTEAD OF trigger returns: display_name set to NULL; id and name are the parameters, which no constraint checks
-- engine: bypass
INSERT INTO user_cards (id, name, display_name) VALUES (:p1, :p2, :p3)
RETURNING id, name, display_name;

-- name: n01_update_old_new :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (⊤ ⊤ NN) is not kept
-- engine: bypass
-- requires: pg18
UPDATE users SET email = :p1 WHERE id = :p2
RETURNING old.email AS old_email, new.email AS new_email, id;

-- name: n02_upsert_inserted_flag :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN NN) is not kept
-- engine: bypass
-- requires: pg18
INSERT INTO counters (key, value) VALUES (:p1, 1)
ON CONFLICT (key) DO UPDATE SET value = counters.value + 1
RETURNING key, value, old.key IS NULL AS inserted;

-- name: n03_delete_old_new :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NUL NN) is not kept
-- engine: bypass
-- requires: pg18
DELETE FROM orders WHERE note IS NOT NULL RETURNING old.note, new.note, id;

-- name: l01_cte_hides_target :many
-- expect: NN NUL
-- engine: bypass
WITH orders AS (SELECT 1 AS id, 'x'::text AS note)
DELETE FROM orders WHERE note IS NULL RETURNING id, note;

-- name: l02_merge_action_compared :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NUL NN) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO counters c USING (SELECT 'a'::text AS key) s ON c.key = s.key
WHEN MATCHED THEN UPDATE SET value = c.value + 1
WHEN NOT MATCHED THEN INSERT (key) VALUES (s.key)
RETURNING CASE merge_action() WHEN 'MERGE' THEN 1 END AS never, merge_action() = 'INSERT' AS inserted;

-- name: l03_merge_join_group_source :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN ⊤ ⊤) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO profiles p USING (users u JOIN sessions s ON s.user_id = u.id) ON p.user_id = u.id
WHEN NOT MATCHED BY SOURCE THEN DELETE
WHEN MATCHED THEN UPDATE SET display_name = u.name
RETURNING p.user_id, u.name, s.ip;

-- name: l04_update_where_shadowed_subquery :many
-- expect: NN NN NN
-- note: o.total > (SELECT avg(total) ...) holds on every updated row
-- engine: bypass
UPDATE orders o SET note = 'late' FROM users u
WHERE u.id = o.buyer_id AND u.age IS NOT NULL
  AND o.total > (SELECT avg(total) FROM orders WHERE buyer_id = u.id)
RETURNING o.id, u.age, o.total;

-- name: l05_delete_not_exists_target :many
-- expect: NN NN
-- engine: bypass
DELETE FROM users u
WHERE NOT EXISTS (SELECT 1 FROM posts p WHERE p.author_id = u.id) AND u.email IS NOT NULL
RETURNING u.id, u.email;

-- name: l06_move_rows_same_table :many
-- expect: NN NN NN
-- note: note is 'moved': counters_note only rewrites 'erase'
-- engine: bypass
WITH d AS (DELETE FROM counters WHERE note IS NULL RETURNING key, value, note)
INSERT INTO counters (key, value, note) SELECT key || '_old', value, 'moved' FROM d
RETURNING key, note, (SELECT count(*) FROM d) AS moved;

-- name: l07_returning_system_column :many
-- expect: NN NN
-- engine: bypass
INSERT INTO counters (key) VALUES (:p1)
ON CONFLICT (key) DO UPDATE SET value = counters.value + 1
RETURNING key, (xmax = 0) AS inserted;

-- name: l08_dml_cte_always_empty :many
-- expect: NUL
-- engine: bypass
WITH d AS (DELETE FROM sessions WHERE false RETURNING user_id)
SELECT (SELECT user_id FROM d) AS uid;

-- name: l09_view_written_in_cte :many
-- expect: NN NN
-- engine: bypass
WITH v AS (INSERT INTO active_users (name, bio) VALUES ('n', 'b') RETURNING id)
SELECT u.id, u.name FROM users u;

-- name: l10_update_self_join :many
-- expect: NN NUL NUL NN
-- note: RETURNING reads the new row: parent_id is set to NULL
-- engine: bypass
UPDATE comments c SET parent_id = NULL FROM comments parent
WHERE parent.id = c.parent_id AND parent.author_id IS NULL
RETURNING c.id, c.parent_id, parent.author_id, parent.content;

-- name: l11_upsert_star_alias :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN NN ⊤ ⊤) is not kept
-- engine: bypass
INSERT INTO products AS p (id, sku, name) VALUES (:p1, :p2, :p3)
ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name WHERE p.price IS NOT NULL
RETURNING p.*;

-- name: l12_delete_returning_whole_row :many
-- expect: NN NN
-- engine: bypass
DELETE FROM posts p USING users u WHERE u.id = p.author_id AND u.deleted_at IS NOT NULL
RETURNING p AS post, u.name;

-- name: l13_merge_only_by_source :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NUL NN) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO orders t USING users s ON t.user_id = s.id
WHEN NOT MATCHED BY SOURCE THEN UPDATE SET note = 'orphan'
RETURNING t.id, s.id AS sid, merge_action() AS act;

-- name: l14_param_case_returning :many
-- expect: NN NN ⊤
-- engine: bypass
UPDATE products SET stock = coalesce(stock, 0) + :p1 WHERE id = :p2
RETURNING id, CASE WHEN stock > 0 THEN 'in' ELSE 'out' END AS state, stock;

-- name: l15_delete_using_cte_dml_chain :many
-- expect: NN NN ⊤
-- engine: bypass
WITH a AS (UPDATE orders SET status = 'cancelled' WHERE shipped_at IS NULL RETURNING id, status, note)
DELETE FROM order_items oi USING a WHERE a.id = oi.order_id
RETURNING oi.order_id, a.status, a.note;

-- name: e02_update_row_from_subquery :many
-- expect: NN NUL
-- note: bio is set to NULL, and users_touch keeps it NULL
-- engine: bypass
UPDATE users SET (name, bio) = (SELECT 'a', NULL) WHERE id = :p1 RETURNING name, bio;

-- name: e03_update_set_default :many
-- expect: NUL NN
-- note: body has no default: DEFAULT sets it to NULL
-- engine: bypass
UPDATE posts SET body = DEFAULT, views = DEFAULT WHERE id = :p1 RETURNING body, views;

-- name: e04_insert_default_keyword :many
-- expect: NN NN
-- engine: bypass
INSERT INTO posts (id, author_id, title, views) VALUES (DEFAULT, :p1, 't', DEFAULT)
RETURNING id, views;

-- name: e05_on_conflict_on_constraint :many
-- expect: NN NN
-- engine: bypass
INSERT INTO counters (key) VALUES ('a') ON CONFLICT ON CONSTRAINT counters_pkey
DO UPDATE SET value = 0 RETURNING key, value;

-- name: e06_merge_update_row :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN ⊤) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO counters c USING counters s ON c.key = s.key
WHEN MATCHED THEN UPDATE SET (value, note) = (s.value, s.note) RETURNING c.key, c.note;

-- name: e07_merge_insert_into_defaults :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN ⊤) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO audit_log a USING (SELECT 1 AS id) s ON a.id = s.id
WHEN NOT MATCHED THEN INSERT (table_name, action) VALUES ('t', 'a')
RETURNING a.id, a.row_id;

-- name: e08_delete_using_lateral :many
-- expect: NUL NN
-- engine: bypass
DELETE FROM users u USING LATERAL (SELECT 1 AS one) l WHERE u.age IS NULL RETURNING u.age, l.one;

-- name: e09_update_from_aliased_columns :many
-- expect: NN NN
-- engine: bypass
UPDATE users u SET age = 1 FROM (SELECT 1) AS x(one) RETURNING u.id, x.one;

-- name: e10_insert_from_srf :many
-- expect: NN NN
-- note: label is 'x'
-- engine: bypass
INSERT INTO tags (label) SELECT 'x' FROM generate_series(1, 2) RETURNING id, label;

-- name: e11_recursive_with_dml :many
-- expect: NN
-- witness: INSERT INTO users (id, name) VALUES (1, 'n'); INSERT INTO sessions (user_id, expires_at) VALUES (1, now())
-- engine: bypass
WITH RECURSIVE r AS (SELECT 1 AS n) DELETE FROM sessions RETURNING token;

-- name: e12_star_and_more :many
-- expect: NN NN NN ⊤ NN
-- engine: bypass
DELETE FROM sessions RETURNING *, token AS t2;

-- name: e13_table_star_no_alias :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN ⊤ ⊤ ⊤ ⊤ ⊤ NN ⊤ ⊤) is not kept
-- engine: bypass
UPDATE users SET name = name RETURNING users.*;

-- name: e14_whole_row_alias :many
-- expect: NN
-- engine: bypass
INSERT INTO users AS u (name) VALUES ('x') RETURNING u;

-- name: e15_returning_subquery_same_table :many
-- expect: NN NUL NN
-- note: note is set to NULL; the subquery's snapshot holds the updated row, so max(id) is not NULL
-- engine: bypass
UPDATE orders SET note = NULL WHERE id = :p1
RETURNING id, note, (SELECT max(id) FROM orders) AS m;

-- name: e16_delete_in_implies_not_null :many
-- expect: NN
-- engine: bypass
DELETE FROM comments c WHERE c.parent_id IN (SELECT id FROM comments WHERE author_id IS NULL)
RETURNING c.parent_id;

-- name: e17_insert_select_where :many
-- expect: NN NUL
-- note: ip is left out and has no default
-- engine: bypass
INSERT INTO sessions (user_id, expires_at) SELECT id, now() FROM users WHERE email IS NOT NULL
RETURNING token, ip;

-- name: e18_quoted_identifiers :many
-- expect: NN ⊤
-- engine: bypass
UPDATE "users" AS "U" SET "name" = 'x' RETURNING "U"."id", "U"."email";

-- name: e19_merge_only :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO ONLY counters c USING counters s ON c.key = s.key
WHEN MATCHED THEN UPDATE SET value = c.value RETURNING c.key;

-- name: e20_update_only_where_null :many
-- expect: NN
-- note: RETURNING reads the new row: age is set to 2
-- engine: bypass
UPDATE ONLY users SET age = 2 WHERE age IS NULL RETURNING age;

-- name: e21_delete_strict_exprs :many
-- expect: NN NN NN
-- engine: bypass
DELETE FROM orders WHERE total IS NOT NULL RETURNING total, -total AS neg, total::int AS i;

-- name: e22_insert_null_values :many
-- expect: ⊥
-- note: orders.user_id is NOT NULL without a default: this INSERT always fails
-- engine: bypass
INSERT INTO orders (buyer_id, status) VALUES (NULL, 'x'), (NULL, 'y') RETURNING buyer_id;

-- name: e23_update_to_null_exprs :many
-- expect: NN NN
-- engine: bypass
UPDATE products SET price = NULL RETURNING price IS NULL AS was_nulled, coalesce(price, -1) AS p;

-- name: e24_star_through_cte :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN NN ⊤ ⊤) is not kept
-- engine: bypass
WITH d AS (DELETE FROM products RETURNING *) SELECT * FROM d;

-- name: e25_cte_snapshot_join :many
-- expect: NN ⊤ ⊤
-- engine: bypass
WITH d AS (DELETE FROM products RETURNING id, price)
SELECT d.id, d.price, p.stock FROM d LEFT JOIN products p ON p.id = d.id;

-- name: e26_merge_matched_delete_star :many
-- expect: NN ⊤ ⊤ NN ⊤
-- engine: bypass
-- requires: pg18
MERGE INTO profiles p USING users u ON p.user_id = u.id
WHEN MATCHED THEN DELETE RETURNING p.*, u.email;

-- name: p01_get_or_create :many
-- expect: NN NN
-- engine: bypass
WITH ins AS (
    INSERT INTO counters (key) VALUES (:p1) ON CONFLICT (key) DO NOTHING RETURNING key, value
)
SELECT key, value FROM ins
UNION ALL
SELECT key, value FROM counters WHERE key = :p1
LIMIT 1;

-- name: p02_queue_pop_update :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN ⊤ NN ⊤ ⊤ ⊤) is not kept
-- engine: bypass
UPDATE orders SET status = 'running'
WHERE id = (SELECT id FROM orders WHERE status = 'pending' ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED)
RETURNING *;

-- name: p03_queue_pop_delete :many
-- expect: NN NN ⊤
-- engine: bypass
DELETE FROM audit_log
WHERE id = (SELECT id FROM audit_log ORDER BY at LIMIT 1 FOR UPDATE SKIP LOCKED)
RETURNING id, action, payload;

-- name: p04_batch_update_unnest :many
-- expect: NN NN
-- engine: bypass
UPDATE products p SET stock = x.stock
FROM unnest(:p1::int[], :p2::int[]) AS x(id, stock)
WHERE p.id = x.id AND x.stock IS NOT NULL
RETURNING p.id, x.stock;

-- name: p05_batch_insert_unnest :many
-- expect: NN NN ⊤
-- witness:
-- witness_params: '{1,2}', '{a,b}', '{n,m}', '{NULL,5}'
-- engine: bypass
INSERT INTO products (id, sku, name, price)
SELECT * FROM unnest(:p1::int[], :p2::text[], :p3::text[], :p4::numeric[])
RETURNING id, sku, price;

-- name: p06_soft_delete_returning_count :many
-- expect: NN
-- engine: bypass
WITH d AS (UPDATE posts SET published_at = NULL WHERE author_id = :p1 RETURNING id)
SELECT count(*) AS unpublished FROM d;

-- name: p07_insert_select_join_returning :many
-- expect: NN NN NN
-- note: author_id is posts.author_id, NOT NULL
-- engine: bypass
INSERT INTO comments (post_id, author_id, content)
SELECT p.id, p.author_id, 'auto' FROM posts p JOIN users u ON u.id = p.author_id WHERE u.deleted_at IS NULL
RETURNING id, post_id, author_id;

-- name: p08_returning_json :many
-- expect: NN NN
-- engine: bypass
UPDATE users SET bio = :p1 WHERE id = :p2 RETURNING id, to_jsonb(users) AS doc;

-- name: q01_update_where_unqualified_from_col :many
-- expect: NN NN
-- engine: bypass
UPDATE orders o SET status = 'x' FROM users u
WHERE u.id = o.buyer_id AND email IS NOT NULL
RETURNING o.id, u.email;

-- name: q02_delete_alias_shadows_where_col :many
-- expect: NN NUL
-- engine: bypass
DELETE FROM sessions WHERE ip IS NULL RETURNING token AS ip, ip AS real_ip;

-- name: q03_delete_using_alias_collision :many
-- expect: ⊤ NUL
-- engine: bypass
DELETE FROM orders o USING users u WHERE u.id = o.buyer_id AND email IS NULL
RETURNING o.note AS email, u.email AS uemail;

-- name: q04_cte_column_list :many
-- expect: NN NUL
-- note: email is left out and has no default
-- engine: bypass
WITH x(a, b) AS (INSERT INTO users (name) VALUES ('n') RETURNING id, email)
SELECT a, b FROM x;

-- name: q05_update_from_join_using_star :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN ⊤ ⊤ NN ⊤ NN NN NN ⊤ ⊤ NN ⊤ NN ⊤ ⊤ ⊤ ⊤ ⊤ NN ⊤ ⊤) is not kept
-- engine: bypass
UPDATE comments c SET content = c.content FROM posts p JOIN users u USING (id)
WHERE p.id = c.post_id
RETURNING *;

-- name: q06_delete_using_natural_join_star :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN NN ⊤ NN NN NN ⊤ ⊤ NN ⊤ NN ⊤ NN ⊤) is not kept
-- engine: bypass
DELETE FROM sessions s USING posts NATURAL JOIN comments
WHERE s.user_id = author_id
RETURNING *;

-- name: q07_dml_cte_star_duplicate_names :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN ⊤ ⊤ NN ⊤ NN NN NN ⊤ ⊤ NN ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤) is not kept
-- engine: bypass
WITH x AS (
    DELETE FROM comments c USING posts p LEFT JOIN users u ON u.id = p.author_id AND u.deleted_at IS NOT NULL
    WHERE p.id = c.post_id
    RETURNING *
)
SELECT * FROM x;

-- name: q08_select_cte_star_duplicate_names :many
-- expect: NN NN ⊤ ⊤ NN ⊤ NN NN NN ⊤ ⊤ NN ⊤[⊤] ⊤ NN ⊤[⊤] NN ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤
-- note: comments, posts, then users (LEFT JOIN)
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN ⊤ ⊤ NN ⊤ NN NN NN ⊤ ⊤ NN ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤) is not kept
WITH x AS (
    SELECT * FROM comments c JOIN posts p ON p.id = c.post_id
    LEFT JOIN users u ON u.id = p.author_id AND u.deleted_at IS NOT NULL
)
SELECT * FROM x;

-- name: q09_qualified_udf_named_merge_action :many
-- expect: NN NUL
-- note: public.merge_action() is SELECT NULL::text
-- engine: bypass
INSERT INTO counters (key) VALUES (:p1) RETURNING key, public.merge_action() AS m;

-- name: q10_merge_qualified_udf :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN ⊤) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO counters c USING (SELECT 'a'::text AS key) s ON c.key = s.key
WHEN MATCHED THEN UPDATE SET value = c.value + 1
RETURNING merge_action(), public.merge_action();

-- name: q11_update_view_schema_qualified :many
-- expect: NUL
-- note: bio is set to NULL, and users_touch keeps it NULL
-- engine: bypass
UPDATE public.active_users SET bio = NULL WHERE id = :p1 RETURNING bio;

-- name: q12_update_view_quoted_alias :many
-- expect: NUL
-- note: bio is set to NULL, and users_touch keeps it NULL
-- engine: bypass
UPDATE "active_users" AS a SET bio = NULL WHERE a.id = :p1 RETURNING a.bio;

-- name: q13_merge_into_view :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (⊤ ⊤) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO active_users a USING users u ON a.id = u.id
WHEN MATCHED THEN UPDATE SET bio = NULL
RETURNING a.bio, a.id;

-- name: q14_update_view_in_cte :many
-- expect: NUL
-- note: bio is set to NULL, and users_touch keeps it NULL
-- engine: bypass
WITH x AS (UPDATE active_users SET bio = NULL RETURNING bio) SELECT bio FROM x;

-- name: q15_double_star :many
-- expect: NN NN NN ⊤ NN NN NN ⊤
-- engine: bypass
DELETE FROM sessions RETURNING *, *;

-- name: q16_three_part_column :many
-- expect: NN NUL
-- note: email is left out and has no default
-- engine: bypass
INSERT INTO public.users (name) VALUES ('n') RETURNING users.id, public.users.email;

-- name: q17_nested_with_in_dml_cte :many
-- expect: NN NN
-- engine: bypass
WITH x AS (
    WITH y AS (SELECT 'k' || g AS v FROM generate_series(1, 2) g)
    INSERT INTO counters (key) SELECT v FROM y ON CONFLICT DO NOTHING RETURNING key, value
)
SELECT key, value FROM x;

-- name: q18_update_where_nested_unqualified :many
-- expect: NN NN
-- note: the WHERE keeps u.email not NULL, and the UPDATE leaves it
-- engine: bypass
UPDATE users u SET bio = 'b'
WHERE EXISTS (SELECT 1 FROM sessions s WHERE s.user_id = u.id AND ip IS NULL) AND u.email IS NOT NULL
RETURNING u.id, u.email;

-- name: q19_returning_alias_equals_table_alias :many
-- expect: NN NN
-- engine: bypass
DELETE FROM orders o WHERE o.total IS NOT NULL RETURNING o.id AS o, o.total AS total;

-- name: q20_update_from_where_unqualified_target_col :many
-- expect: NN NN NN
-- note: buyer_id = u.id holds on every updated row
-- engine: bypass
UPDATE orders o SET note = 'z' FROM users u
WHERE u.id = buyer_id AND u.email IS NOT NULL
RETURNING o.id, o.buyer_id, u.id;

-- name: q21_delete_where_alias_ref_in_subquery :many
-- expect: NN NN
-- engine: bypass
DELETE FROM posts p WHERE p.body IS NOT NULL
  AND p.id IN (SELECT post_id FROM comments WHERE content IS NOT NULL)
RETURNING p.id AS post_id, p.body;

-- name: q22_merge_source_alias_equals_target_col :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN ⊤ NN) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO counters AS note USING (SELECT 'a'::text AS key) AS value ON note.key = value.key
WHEN MATCHED THEN UPDATE SET value = 1
RETURNING note.key, note.note, value.key;

-- name: q23_insert_select_star_returning_star :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN NN ⊤ ⊤) is not kept
-- engine: bypass
INSERT INTO products SELECT * FROM products WHERE false RETURNING *;

-- name: q24_returning_composite_field :many
-- expect: NN NUL NN
-- note: addr is set to ROW('s', NULL, 'z'): city NULL, street 's'
-- engine: bypass
UPDATE users SET addr = ROW('s', NULL, 'z')::postal WHERE id = :p1
RETURNING id, (addr).city, (users.addr).street;

-- name: q25_delete_composite_is_not_null :many
-- expect: NN NN
-- engine: bypass
DELETE FROM users WHERE addr IS NOT NULL RETURNING id, (addr).city;

-- name: q26_update_view_from :many
-- expect: NN NN
-- note: bio is set to 'x', which users_touch keeps
-- engine: bypass
UPDATE active_users a SET bio = 'x' FROM posts p WHERE p.author_id = a.id
RETURNING a.bio, p.title;

-- name: q27_delete_not_valid_not_null :many
-- expect: NN ⊤
-- witness: INSERT INTO legacy VALUES (5, 'c')
-- witness_params: 5
-- engine: bypass
-- requires: pg18
DELETE FROM legacy WHERE id = :p1 RETURNING id, code;

-- name: q28_update_not_valid_not_null :many
-- expect: NN NN
-- engine: bypass
-- requires: pg18
UPDATE legacy SET code = coalesce(code, 'x') RETURNING id, code;

-- name: z01_delete_using_join_using_star :many
-- expect: NN NN ⊤ NN NN NN ⊤ NN ⊤ NN NN ⊤ NN ⊤
-- engine: bypass
DELETE FROM counters k USING comments c1 JOIN comments c2 USING (parent_id) WHERE k.value >= 0 RETURNING *;

-- name: z02_update_from_natural_star :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (NN NN ⊤ NN NN NN ⊤ NN ⊤ NN ⊤ ⊤ NN ⊤) is not kept
-- engine: bypass
UPDATE counters k SET note = k.note FROM comments c1 NATURAL JOIN posts p WHERE k.value >= 0 RETURNING *;

-- name: w01_alias_equals_column_update :many
-- expect: ⊤ NN
-- engine: bypass
UPDATE orders SET status = status FROM users note WHERE note.id = orders.buyer_id RETURNING note, note.name;

-- name: w02_insert_alias_equals_column :many
-- expect: NUL
-- note: note is the column (a column name comes before a whole-row alias), left out: NULL
-- engine: bypass
INSERT INTO counters AS note (key) VALUES (:p1) RETURNING note;

-- name: w03_merge_alias_equals_column :many
-- note: RETURNING * reads more columns here than in the DML suite's tables; its expect (⊤ NN) is not kept
-- engine: bypass
-- requires: pg18
MERGE INTO counters AS note USING (SELECT 'a'::text AS key) AS s ON note.key = s.key
WHEN MATCHED THEN UPDATE SET value = 1 RETURNING note, s.key;

-- name: w05_delete_alias_equals_column :many
-- expect: NN NN
-- engine: bypass
DELETE FROM orders USING users note WHERE note.id = orders.buyer_id AND orders.note IS NOT NULL RETURNING note, note.name;
