-- Real queries, from six applications and services, adapted: their tables and columns replaced
-- by this database's, their structure kept. `-- source:` is the project, the file and the name of
-- the original:
--   realworld   https://github.com/nsidnev/fastapi-realworld-example-app, commit 029eb7781, folder
--               app/db/queries/sql. MIT License, Copyright (c) 2019 Nik Sidnev
--   simplebank  https://github.com/techschool/simplebank, commit 97f000fe5, folder db/query. MIT
--               License, Copyright (c) 2023 Quang Pham
--   sqlc        https://github.com/sqlc-dev/sqlc, commit 3b51bc599, folder examples. MIT License,
--               Copyright (c) 2024 Riza, Inc.
--   nakama      https://github.com/heroiclabs/nakama, commit 50fa3bfe5, folder server. Apache
--               License 2.0
--   crates.io   https://github.com/rust-lang/crates.io, commit 895ffdd12. MIT License (or Apache
--               2.0, at the user's choice), Copyright (c) 2014 The Rust Project Developers
--   quickwit    https://github.com/quickwit-oss/quickwit, commit 28f174784, folder
--               quickwit/quickwit-metastore/src/metastore/postgres/queries. Apache License 2.0,
--               Copyright 2021-Present Datadog, Inc.

-- name: is_post_commented_by :one
-- source: realworld articles.sql is-article-in-favorites
-- expect: NN
SELECT CASE WHEN count(author_id) > 0 THEN TRUE ELSE FALSE END AS commented
FROM comments
WHERE author_id = (SELECT id FROM users WHERE name = :name AND email = :email)
  AND post_id = (SELECT id FROM posts WHERE title = :title LIMIT 1);

-- name: comments_count_of_post :one
-- source: realworld articles.sql get-favorites-count-for-article
-- expect: NN
SELECT count(*) as comments_count
FROM comments
WHERE post_id = (SELECT id FROM posts WHERE title = :title LIMIT 1);

-- name: comments_of_post_by_title :many
-- source: realworld tags.sql get-tags-for-article-by-slug
-- expect: NN ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO posts (id, author_id, title) VALUES (2, 1, 'b'); INSERT INTO comments (post_id, author_id, content) VALUES (2, 1, 'a')
-- witness_params: 'b'
SELECT u.name, u.bio
FROM users u
         INNER JOIN comments c ON
        u.id = c.author_id
        AND
        c.post_id = (SELECT id FROM posts WHERE title = :title LIMIT 1);

-- name: post_by_title :one
-- source: realworld articles.sql get-article-by-slug
-- expect: NN NN ⊤ ⊤ NN
-- note: posts.author_id is a NOT NULL foreign key: the subquery always finds the author, whose name is NOT NULL
SELECT id,
       title,
       body,
       published_at,
       (SELECT name FROM users WHERE id = author_id) AS author_name
FROM posts
WHERE title = :title
LIMIT 1;

-- name: posts_for_feed :many
-- source: realworld articles.sql get-articles-for-feed
-- expect: NN NN ⊤ NN NN
-- witness: INSERT INTO users (id, name, email) VALUES (1, 'a', 'a@x'); INSERT INTO posts (id, author_id, title, body) VALUES (1, 1, 't', NULL), (2, 1, 'u', 'b'); INSERT INTO comments (post_id, author_id, content) VALUES (1, 1, 'c'), (2, 1, 'c')
-- witness_params: 'a@x', NULL, NULL
SELECT p.id,
       p.title,
       p.body,
       p.message,
       (
           SELECT name
           FROM users
           WHERE id = p.author_id
       ) AS author_name
FROM posts p
         INNER JOIN comments c ON
        c.post_id = p.id AND
        c.author_id = (SELECT id FROM users WHERE email = :follower_email)
ORDER BY p.published_at
LIMIT :limit
OFFSET
:offset;

-- name: comments_with_author :many
-- source: realworld comments.sql get-comments-for-article-by-slug
-- expect: NN NN ⊤ ⊤
-- witness: INSERT INTO users (id, name) VALUES (2, 'a'); INSERT INTO posts (id, author_id, title) VALUES (1, 2, 'a'); INSERT INTO comments (post_id, content, created_at) VALUES (1, 'a', NULL)
-- witness_params: 'a'
SELECT c.id,
       c.content,
       c.created_at,
       (SELECT name FROM users WHERE id = c.author_id) as author_name
FROM comments c
         INNER JOIN posts p ON c.post_id = p.id AND (p.title = :title);

-- name: is_following :one
-- source: realworld profiles.sql is-user-following-for-another
-- expect: NN
SELECT CASE
           WHEN author_id IS NULL THEN
               FALSE
           ELSE
               TRUE
           END AS is_following
FROM users u
         LEFT OUTER JOIN comments c ON u.id = c.author_id
    AND c.post_id = (
        SELECT id
        FROM posts
        WHERE title = :title
        LIMIT 1)
WHERE u.name = :name
LIMIT 1;

-- name: create_post :one
-- source: realworld articles.sql create-new-article
-- engine: bypass
-- expect: NN NN ⊤ NN
-- witness: INSERT INTO users (name, email) VALUES ('a', 'a@x')
-- witness_params: 'a@x', 'a', NULL
-- note: posts.author_id refuses a NULL: when the INSERT succeeds, author_subquery had its row
WITH author_subquery AS (
    SELECT id, name
    FROM users
    WHERE email = :author_email
)
INSERT
INTO posts (title, body, author_id)
VALUES (:title, :body, (SELECT id FROM author_subquery))
RETURNING
    id,
    title,
    body,
        (SELECT name FROM author_subquery) as author_name;

-- name: update_post :one
-- source: realworld articles.sql update-article
-- engine: bypass
-- expect: NN ⊤
-- witness: INSERT INTO users (id, name, email) VALUES (1, 'a', 'a@x'); INSERT INTO posts (author_id, title, published_at) VALUES (1, 't', NULL), (1, 't', '2024-01-01')
-- witness_params: 'n', NULL, NULL, 't', 'a@x'
UPDATE posts
SET title = :new_title,
    body  = :new_body,
    links = :new_links
WHERE title = :title
  AND author_id = (SELECT id FROM users WHERE email = :author_email)
RETURNING message, published_at;

-- name: product_for_update :one
-- source: simplebank account.sql GetAccountForUpdate
-- expect: NN NN NN ⊤ ⊤ NN NN[⊤]
SELECT * FROM products
WHERE id = :id LIMIT 1
FOR NO KEY UPDATE;

-- name: list_messages :many
-- source: simplebank transfer.sql ListTransfers
-- expect: NN NN NN ⊤ NN NN NN
SELECT * FROM notification
WHERE
    sender_id = :sender_id OR
    receiver_id = :receiver_id
ORDER BY id
LIMIT :page_size
OFFSET :skip;

-- name: update_user :one
-- source: simplebank user.sql UpdateUser
-- engine: bypass
-- expect: NN NN ⊤ ⊤ ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'a')
-- witness_params: NULL, NULL, NULL, NULL, 1
UPDATE users
SET
  name = COALESCE(:name, name),
  email = COALESCE(:email, email),
  age = COALESCE(:age, age),
  born = COALESCE(:born, born)
WHERE
  id = :id
RETURNING id, name, email, age, born;

-- name: add_to_counter :one
-- source: simplebank account.sql AddAccountBalance
-- engine: bypass
-- expect: NN NN ⊤
-- witness: INSERT INTO counters (key) VALUES ('a')
-- witness_params: 1, 'a'
UPDATE counters
SET value = value + :amount
WHERE key = :key
RETURNING *;

-- name: mark_notification_read :one
-- source: simplebank verify_email.sql UpdateVerifyEmail
-- engine: bypass
-- expect: NN NN NN ⊤ NN NN NN
-- witness: INSERT INTO user_account (id, username, email, hashed_password) VALUES ('00000000-0000-0000-0000-000000000001', 'a', 'a@x', ''), ('00000000-0000-0000-0000-000000000002', 'b', 'b@x', ''); INSERT INTO friendship (id, sender_id, receiver_id, status) VALUES (1, '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002', 'pending'); INSERT INTO notification (id, type, created_at, friendship_id, sender_id, receiver_id) VALUES (1, 't', '2099-01-01', 1, '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002')
-- witness: INSERT INTO user_account (id, username, email, hashed_password) VALUES ('00000000-0000-0000-0000-000000000001', 'a', 'a@x', ''), ('00000000-0000-0000-0000-000000000002', 'b', 'b@x', ''); INSERT INTO friendship (id, sender_id, receiver_id, status) VALUES (1, '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002', 'pending'); INSERT INTO notification (id, type, created_at, sender_id, receiver_id) VALUES (1, 't', '2099-01-01', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002')
-- witness_params: 1, 't'
UPDATE notification
SET
    read = TRUE
WHERE
    id = :id
    AND type = :type
    AND read = FALSE
    AND created_at > now()
RETURNING *;

-- name: posts_by_tags :many
-- source: sqlc booktest/postgresql BooksByTags
-- expect: NN NN NN NN[⊤]
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO posts (author_id, title, tags) VALUES (1, 'a', '{2,3,NULL}')
-- witness_params: '{NULL,3,NULL}'
-- note: posts.author_id is a NOT NULL foreign key: the LEFT JOIN always finds the author, whose name is NOT NULL
SELECT
  posts.id,
  title,
  name,
  tags
FROM posts
LEFT JOIN users ON posts.author_id = users.id
WHERE tags && :tags::text[];

-- name: address_count_by_country :many
-- source: sqlc ondeck/postgresql VenueCountByCity
-- expect: NN NN
SELECT
    country,
    count(*)
FROM app.addresses
GROUP BY 1
ORDER BY 1;

-- name: posts_by_title_and_reviewer :many
-- source: sqlc booktest/postgresql BooksByTitleYear
-- expect: NN NN NN ⊤ ⊤ NN ⊤[⊤] NN NN ⊤[⊤] NN ⊤
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO posts (author_id, title, published_at, tags, reviewer_id, scores, links) VALUES (1, 'a', '2024-01-01', '{a,NULL}', 2, '{1,NULL}', '{}')
-- witness: INSERT INTO users (id, name) VALUES (1, 'a'); INSERT INTO posts (author_id, title, body, reviewer_id) VALUES (1, 'b', 'a', 2)
-- witness_params: 'a', 2
-- witness_params: 'b', 2
SELECT * FROM posts
WHERE title = :title AND reviewer_id = :reviewer_id;

-- name: user_with_sessions :one
-- source: nakama core_account.go GetAccount
-- expect: NN ⊤ ⊤ NN NN[NN]
SELECT u.name, u.email, u.age, u.created_at,
    array(select concat_ws('|', s.ip, s.token) from sessions s where u.id = s.user_id)
FROM users u
WHERE u.id = :id;

-- name: friends_of :many
-- source: nakama core_friend.go ListFriends
-- expect: NN NN NN NN NN
SELECT user_account.id, username, email, last_update, status
FROM user_account, friendship
WHERE user_account.id = receiver_id AND sender_id = :sender_id;

-- name: mutual_friends :many
-- source: nakama core_friend.go ListFriendsOfFriends
-- expect: NN NN
-- witness: INSERT INTO user_account (id, username, email, hashed_password) VALUES ('00000000-0000-0000-0000-000000000001', 'b', 'a', ''), ('00000000-0000-0000-0000-000000000003', 'a', 'b', ''); INSERT INTO friendship (sender_id, receiver_id, status) VALUES ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000003', 'accepted')
-- witness_params: '{00000000-0000-0000-0000-000000000002,00000000-0000-0000-0000-000000000001,00000000-0000-0000-0000-000000000001}', '00000000-0000-0000-0000-000000000001'
SELECT sender_id, receiver_id
FROM friendship
WHERE sender_id = ANY(:user_ids::UUID[])
    AND receiver_id != :user_id
    AND receiver_id != ALL(:user_ids::UUID[])
    AND status = 'accepted';

-- name: read_products :many
-- source: nakama core_storage.go StorageReadObjects
-- expect: NN NN NN ⊤
-- witness: INSERT INTO app.products (sku, category, title, price) VALUES ('a', 'c', 'x', 1), ('b', 'c', 'y', NULL)
-- witness_params: '{a,b}', '{c,c}'
SELECT sku, category, title, price
FROM app.products
NATURAL JOIN ROWS FROM (
    unnest(:skus::text[]),
    unnest(:categories::text[])
) t(sku, category);

-- name: events_before_cursor :many
-- source: nakama core_wallet.go ListWalletLedger
-- expect: NN ⊤ ⊤ NN
-- witness: INSERT INTO app.events (user_id, kind, happened_at) VALUES (1, 'a', '2024-01-01')
-- witness_params: 1, '2024-02-01', NULL
SELECT id, payload, amount_txt, happened_at
FROM app.events
WHERE user_id = :user_id::BIGINT
    AND (user_id, happened_at, id) < (:user_id::BIGINT, :cursor_time, :cursor_id::BIGINT);

-- name: count_unblocked :one
-- source: nakama core_user.go UserExistsAndDoesNotBlock
-- expect: NN
SELECT COUNT(id)
FROM user_account
WHERE id = :id::UUID AND NOT EXISTS (
    SELECT status
    FROM friendship
    WHERE sender_id = :id::UUID AND receiver_id = :blocked_id::UUID AND status = 'blocked'
);

-- name: subcategories :many
-- source: crates.io crates/crates_io_database/src/models/subcategories.sql
-- expect: NN NN NN ⊤ NN
-- witness: INSERT INTO store.categories (id, parent_id, name, slug) VALUES (1, NULL, 'lang::sql', 'sql'), (2, 1, 'lang::c', 'c')
-- witness_params: 'lang'
SELECT c.id, c.name, c.slug, c.parent_id,
    COALESCE ((
        SELECT sum(c2.parent_id)::int
        FROM store.categories as c2
        WHERE c2.slug = c.slug
            OR c2.slug LIKE c.slug || '::%'
    ), 0) as categories_cnt
FROM store.categories as c
WHERE c.name ILIKE :name || '::%'
    AND c.name NOT ILIKE :name || '::%::%';

-- name: toplevel_categories :many
-- source: crates.io crates/crates_io_database/src/models/toplevel.sql
-- expect: NN NN NN NN
SELECT
    c.id,
    c.name,
    c.slug,
    sum(length(c2.slug))::int as slugs_length
FROM store.categories as c
INNER JOIN store.categories c2 ON split_part(c2.slug, '::', 1) = c.slug
WHERE split_part(c.slug, '::', 1) = c.slug
GROUP BY c.id
LIMIT :limit
OFFSET :offset;

-- name: followed_posts :many
-- source: crates.io src/controllers/user/me.rs
-- expect: NN
WITH followed_posts AS MATERIALIZED (
    SELECT posts.id, posts.published_at
    FROM comments
    JOIN posts ON posts.id = comments.post_id
    WHERE comments.author_id = :user_id
)
SELECT id
FROM followed_posts
ORDER BY published_at DESC
LIMIT :limit
OFFSET :offset;

-- name: sync_counters :one
-- source: crates.io src/worker/jobs/downloads/sync_reverse_dependencies.sql
-- engine: bypass
-- expect: ⊤ NN
WITH batch AS (
    -- Select the next batch of counters, starting after the last one of the
    -- previous batch.
    SELECT key, value
    FROM counters
    WHERE key > :after_key
    ORDER BY key
    LIMIT :batch_size
), updated AS (
    -- Update the stock of all outdated products named like one of these
    -- counters.
    UPDATE products
    SET stock = batch.value
    FROM batch
    WHERE products.sku = batch.key
      AND products.stock IS DISTINCT FROM batch.value
    RETURNING 1
)
-- Return the last counter of the batch, or `NULL` if there are none left,
-- and the number of updated rows.
SELECT (SELECT MAX(key) FROM batch) AS last_key,
       (SELECT COUNT(*) FROM updated) AS count;

-- name: products_by_id_or_sku :many
-- source: quickwit indexes_metadata.sql
-- expect: NN NN NN ⊤ ⊤ NN NN[⊤]
SELECT
    *
FROM
    products
WHERE
    id = ANY (:ids)
    OR sku = ANY (:skus);

-- name: acquire_orders :many
-- source: quickwit shards/acquire.sql
-- engine: bypass
-- expect: NN ⊤ NN
-- witness: INSERT INTO orders (id, user_id) VALUES (3, 1)
-- witness: INSERT INTO orders (id, user_id) VALUES (1, 1)
-- witness_params: 'a', 1, '{3,3,3}'
-- witness_params: NULL, 1, '{1}'
UPDATE
    orders
SET
    note = :token
WHERE
    user_id = :user_id
    AND id = ANY (:order_ids)
    AND (
        :token LIKE '%/%' -- presented token is legacy: always takes
        OR note IS NULL -- never acquired: free to take
        OR note = '' -- empty placeholder: free to take
        OR note LIKE '%/%' -- recorded token is legacy: superseded by any other
        OR :token >= note -- take only if ours is newer-or-equal
    )
RETURNING
    id, note, status;

-- name: open_counter :one
-- source: quickwit shards/open.sql
-- engine: bypass
-- expect: NN NN ⊤
INSERT INTO counters(key, value, note)
    VALUES (:key, :value, :note)
ON CONFLICT
    DO NOTHING
RETURNING
    *;
