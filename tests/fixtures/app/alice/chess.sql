-- what a chess site asks its database, on the user's schema (db/backend.sql): accounts and
-- their board preferences, friendships, notifications, open challenges, games. The user's own
-- queries are in app/bob/.

-- name: profile :one
-- note: a user without preferences yet: board and pieceset NULL (LEFT JOIN)
-- expect: NN NN NN ⊤ ⊤
SELECT ua.username, ua.email, ua.joined_at, up.board, up.pieceset
FROM user_account ua LEFT JOIN user_preference up ON up.user_id = ua.id
WHERE ua.id = :user_id;

-- name: friends :many
-- expect: NN NN NN
SELECT ua.id, ua.username, f.last_update
FROM friendship f
JOIN user_account ua
  ON ua.id = CASE WHEN f.sender_id = :user_id THEN f.receiver_id ELSE f.sender_id END
WHERE (f.sender_id = :user_id OR f.receiver_id = :user_id) AND f.status = 'accepted';

-- name: friend_requests :many
-- note: the sender's board, NULL when the sender has no preferences
-- expect: NN NN ⊤
SELECT f.id, s.username, p.board
FROM friendship f
JOIN user_account s ON s.id = f.sender_id
LEFT JOIN user_preference p ON p.user_id = s.id
WHERE f.receiver_id = :user_id AND f.status = 'pending';

-- name: unread_count :fetchval
-- expect: NN
SELECT count(*) FROM notification n WHERE n.receiver_id = :user_id AND NOT n.read;

-- name: inbox :many
-- note: a notification about a friendship points at it, the others don't
-- expect: NN NN NN ⊤ NN
SELECT n.id, n.type, s.username, n.friendship_id, n.created_at
FROM notification n JOIN user_account s ON s.id = n.sender_id
WHERE n.receiver_id = :user_id
ORDER BY n.created_at DESC;

-- name: open_challenges :many
-- note: a challenge's sender may be gone (ON DELETE SET NULL): its name NULL
-- expect: NN ⊤ NN NN
SELECT ch.challenge_id, sender.username, ch.color_choice, ch.expire_at
FROM challenge ch LEFT JOIN user_account sender ON sender.id = ch.sender_id
WHERE ch.receiver_id IS NULL AND ch.status = 'created' AND ch.expire_at > now();

-- name: games_of :many
-- note: the opponent, NULL when their account is gone or the seat is still empty
-- expect: NN NN ⊤ NN
SELECT g.game_id, g.status, opponent.username, g.pub_date
FROM game g
LEFT JOIN user_account opponent
  ON opponent.id = CASE WHEN g.white_id = :user_id THEN g.black_id ELSE g.white_id END
WHERE :user_id IN (g.white_id, g.black_id)
ORDER BY g.pub_date DESC;

-- name: game_state :one
-- expect: NN ⊤ ⊤
-- witness: INSERT INTO game (id, game_id, clock) VALUES (1, 'g1', NULL)
-- witness_params: 'g1'
SELECT g.status, g.moves, g.clock FROM game g WHERE g.game_id = :game_id;

-- name: most_active :many
-- note: count is never NULL, 0 for a user without games
-- expect: NN NN
SELECT ua.username, count(g.id) AS games
FROM user_account ua LEFT JOIN game g ON ua.id IN (g.white_id, g.black_id)
GROUP BY ua.id, ua.username
ORDER BY games DESC
LIMIT :n;

-- name: last_seen :one
-- note: the last game's date, else the date the user joined: never NULL
-- expect: NN
SELECT coalesce(max(g.pub_date), ua.joined_at) AS last_seen
FROM user_account ua LEFT JOIN game g ON ua.id IN (g.white_id, g.black_id)
WHERE ua.id = :user_id
GROUP BY ua.joined_at;
