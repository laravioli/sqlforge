-- Real queries, from procrastinate (a task queue for Python):
-- https://github.com/procrastinate-org/procrastinate, commit de0a2c0d2, file
-- procrastinate/sql/queries.sql. MIT License, Copyright (c) 2019-2021, PeopleDoc. Adapted: its
-- tables and columns replaced by this database's (a job is a friendship, its events the
-- notifications about it), its structure kept. `-- source:` is the name of the original.

-- name: stalled_by_started :many
-- source: select_stalled_jobs_by_started
-- expect: NN NN NN NN NN
-- witness: INSERT INTO user_account (id, username, email, hashed_password) VALUES ('00000000-0000-0000-0000-000000000001', 'a', 'a@x', ''), ('00000000-0000-0000-0000-000000000002', 'b', 'b@x', ''); INSERT INTO friendship (id, sender_id, receiver_id, status) VALUES (1, '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002', 'pending'); INSERT INTO notification (type, created_at, friendship_id, sender_id, receiver_id) VALUES ('started', '2024-01-01', 1, '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002')
-- witness_params: NULL, NULL, '60'
-- note: the HAVING compares max(created_at), so it is set on every row
SELECT
    f.id, status, f.sender_id, last_update,
    MAX(n.created_at) AS started_at
FROM friendship f
JOIN notification n
    ON n.friendship_id = f.id
WHERE n.type = 'started'
    AND f.status = 'pending'
    AND (:sender_id::uuid IS NULL OR f.sender_id = :sender_id)
    AND (:receiver_id::uuid IS NULL OR f.receiver_id = :receiver_id)
GROUP BY f.id
HAVING MAX(n.created_at) < NOW() - (:nb_seconds || 'SECOND')::INTERVAL;

-- name: stalled_by_heartbeat :many
-- source: select_stalled_jobs_by_heartbeat
-- expect: NN NN ⊤ ⊤ ⊤
-- witness: INSERT INTO challenge (challenge_id, status, color_choice, color, initial_fen) VALUES ('a', 'created', 'rand', 'b', 'a')
-- witness: INSERT INTO user_account (id, username, email, hashed_password) VALUES ('00000000-0000-0000-0000-000000000001', 'a', 'a', ''); INSERT INTO user_account (id, username, email, hashed_password, joined_at) VALUES ('00000000-0000-0000-0000-000000000002', 'b', 'b', '', '2024-01-01'); INSERT INTO challenge (challenge_id, sender_id, receiver_id, status, color_choice, color, initial_fen) VALUES ('a', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002', 'created', 'rand', 'b', 'a')
-- witness_params: NULL, NULL, NULL
-- witness_params: '75001', NULL, NULL
WITH stalled_members AS (
    SELECT id
    FROM user_account
    WHERE joined_at < NOW() - (:seconds_since_joined || ' SECOND')::INTERVAL
)
SELECT c.id, c.status, c.time_control, c.receiver_id, c.sender_id
FROM challenge c
LEFT JOIN stalled_members sm ON sm.id = c.receiver_id
WHERE c.status = 'created'
    AND (:color::chesscolor IS NULL OR c.color = :color)
    AND (:initial_fen::varchar IS NULL OR c.initial_fen = :initial_fen)
    AND (c.receiver_id IS NULL OR sm.id IS NOT NULL);

-- name: friendship_status :one
-- source: get_job_status
-- expect: NN
SELECT status FROM friendship WHERE id = :friendship_id;

-- name: check_connection :one
-- source: check_connection
-- expect: NN
-- note: NULL for a table that doesn't exist: this one does
SELECT to_regclass('public.friendship') AS check;

-- name: count_by_status :many
-- source: count_jobs_status
-- expect: NN NN
SELECT count(*) AS count, status FROM friendship GROUP BY status;

-- name: list_friendships :many
-- source: list_jobs
-- expect: NN NN NN NN NN
SELECT
    id,
    sender_id,
    receiver_id,
    status,
    last_update
FROM friendship
WHERE (:ids::int[] IS NULL OR id = ANY(:ids::int[]))
    AND (:sender_id::uuid IS NULL OR sender_id = :sender_id)
    AND (:receiver_id::uuid IS NULL OR receiver_id = :receiver_id)
    AND (:status::friendshipstatus IS NULL OR status = :status)
ORDER BY id ASC;

-- name: list_senders :many
-- source: list_queues
-- expect: NN NN NN
-- note: the subquery reads the same jobs as its group, whose own rows it finds: it has one status at least
WITH jobs AS (
    SELECT id,
        sender_id,
        receiver_id,
        status,
        last_update
    FROM friendship
    WHERE (:sender_id::uuid IS NULL OR sender_id = :sender_id)
        AND (:receiver_id::uuid IS NULL OR receiver_id = :receiver_id)
        AND (:status::friendshipstatus IS NULL OR status = :status)
)
SELECT sender_id AS name,
    COUNT(id) AS jobs_count,
    (WITH stats AS (
        SELECT status,
            COUNT(*) AS jobs_count
        FROM jobs
        WHERE sender_id = j.sender_id
        GROUP BY status
        )
        SELECT json_object_agg(status, jobs_count) FROM stats
    ) AS stats
FROM jobs AS j
GROUP BY name
ORDER BY name;

-- name: list_time_controls :many
-- source: list_locks
-- expect: NN NN NN
WITH jobs AS (
    SELECT
        id,
        time_control,
        status
    FROM challenge
    WHERE (:color::chesscolor IS NULL OR color = :color)
        AND (:sender_id::uuid IS NULL OR sender_id = :sender_id)
        AND (:status::challengestatus IS NULL OR status = :status)
        AND (:time_control::varchar IS NULL OR time_control = :time_control)
        AND time_control IS NOT NULL
), locks AS (
    SELECT
        time_control,
        status,
        count(id) AS jobs_count
    FROM jobs
    GROUP BY time_control, status
)
SELECT
    time_control AS name,
    sum(jobs_count) AS jobs_count,
    json_object_agg(status, jobs_count) AS stats
FROM locks
GROUP BY name
ORDER BY name;

-- name: unread_requests :many
-- source: list_jobs_to_abort
-- expect: NN
-- witness: INSERT INTO user_account (id, username, email, hashed_password) VALUES ('00000000-0000-0000-0000-000000000001', 'a', 'a', ''); INSERT INTO notification (type, sender_id, receiver_id) VALUES ('friend_request', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001')
SELECT id FROM notification
WHERE type = 'friend_request'
    AND read = false
    AND (:receiver_id::uuid IS NULL OR receiver_id = :receiver_id);

-- name: delete_old_friendships :many
-- source: delete_old_jobs
-- engine: bypass
-- expect: NN NN
-- witness: INSERT INTO user_account (id, username, email, hashed_password) VALUES ('00000000-0000-0000-0000-000000000002', 'a', 'a', ''), ('00000000-0000-0000-0000-000000000001', 'b', 'b', ''); INSERT INTO friendship (id, sender_id, receiver_id, status) VALUES (1, '00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001', 'blocked'); INSERT INTO notification (type, friendship_id, sender_id, receiver_id) VALUES ('a', 1, '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001')
-- witness_params: '{{pending,blocked,blocked},{pending,blocked,blocked}}', NULL, NULL
DELETE FROM friendship f
WHERE f.status = ANY(:statuses::friendshipstatus[])
    AND (:sender_id::uuid IS NULL OR f.sender_id = :sender_id)
    AND EXISTS (
        SELECT 1 FROM notification n
        WHERE n.friendship_id = f.id
    )
    AND NOT EXISTS (
        SELECT 1 FROM notification n
        WHERE n.friendship_id = f.id
            AND n.created_at >= NOW() - (:nb_hours || 'HOUR')::INTERVAL
    )
RETURNING f.id, f.status;
