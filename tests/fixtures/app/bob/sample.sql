
--name: select_user:one
-- expect: NN NN NN NN NN NN NN
SELECT ua.*
FROM user_account AS ua
WHERE ua.id = :user_id;

--name: select_username:one
-- expect: NN
SELECT ua.username as nickname
FROM user_account ua
WHERE ua.id = :user_id;

-- name: by_id_full_user :one
-- expect: NN NN NN NN NN NN NN NN@public.user_preference
SELECT ua.*, up AS preference
FROM user_account ua join user_preference up ON ua.id = up.user_id
WHERE ua.id = :user_id;


--name : update_notif : exec
UPDATE notification n
SET "read" = true
WHERE n.receiver_id = :receiver_id AND n."read" = false;


-- name: delete_notif:exec
DELETE FROM notification n
WHERE n.receiver_id = :receiver_id;


-- name: accept_friend :exec
WITH new_friendship AS (
    INSERT INTO friendship (sender_id, receiver_id, status)
    VALUES (:sender_id,:receiver_id,'pending')
    RETURNING sender_id, receiver_id, id
)
INSERT INTO notification (sender_id, receiver_id, friendship_id, type)
SELECT sender_id, receiver_id, id, 'friend_request' FROM new_friendship;

--name: list_chall:many
-- expect: NN NN NN NN NN NN ⊤ NN@public.user_base ⊤@public.user_base
-- note: the WHERE keeps a row only with sender_id or receiver_id = :user_id, and the CHECK makes a receiver need a sender: sender_id is not NULL, and its foreign key finds the user
SELECT ch.challenge_id, ch.status, ch.color_choice, ch.color, ch.initial_fen, ch.pub_date, ch.time_control, ub AS sender, ub2 AS receiver
FROM challenge ch LEFT OUTER JOIN user_base ub ON ch.sender_id = ub.id LEFT OUTER JOIN user_base ub2 ON ch.receiver_id = ub2.id
WHERE ch.sender_id = :user_id OR ch.receiver_id = :user_id
ORDER BY ch.pub_date DESC;

--name: create_chall:execmany
INSERT INTO challenge (challenge_id, sender_id, receiver_id, color_choice, color, time_control)
VALUES (:chall_id,:sender_id,:receiver_id,:color_choice,:color,:time_control);

--name: create_game:exec
INSERT INTO game (game_id, white_id, black_id, status)
VALUES (:game_id,:white_id,:black_id, 'created');

--name: get_notifications:many
-- expect: NN NN NN ⊤ NN NN NN NN
SELECT n.*,uas.username AS sender
FROM notification n 
JOIN user_account uas ON n.sender_id = uas.id
WHERE n.receiver_id = :receiver_id
ORDER BY n.created_at DESC;

--name: unread_count:fetchval
-- expect: NN
SELECT count(*) AS unread_count
FROM notification n
WHERE n.receiver_id = :receiver_id
AND n.read = false;

--name: list_friendship:many
-- expect: NN NN NN NN
-- witness: INSERT INTO user_account (id, username, email, hashed_password) VALUES ('00000000-0000-0000-0000-000000000001', 'a', 'a@x', '\x00'), ('00000000-0000-0000-0000-000000000002', 'b', 'b@x', '\x00'); INSERT INTO friendship (id, sender_id, receiver_id, status) VALUES (1, '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002', 'accepted')
-- witness_params: '00000000-0000-0000-0000-000000000001', 'accepted'
SELECT ua.id, ua.username, uf.last_update, uf.direction
FROM user_account ua
JOIN (
    SELECT friendship.receiver_id AS friend_id, friendship.last_update AS last_update, 'outgoing' AS direction
    FROM friendship
    WHERE friendship.sender_id = :user_id AND friendship.status = :f_status
        UNION ALL
    SELECT friendship.sender_id AS friend_id, friendship.last_update AS last_update, 'incoming' AS direction
    FROM friendship
    WHERE friendship.receiver_id = :user_id AND friendship.status = :f_status) AS uf
ON ua.id = uf.friend_id
ORDER BY uf.last_update DESC;

--name: accept_request:execmany
WITH accepted_friendship AS (
    UPDATE friendship f
    SET status = 'accepted'
    WHERE f.sender_id = :sender_id AND f.receiver_id = :receiver_id AND f.status = 'pending'
    RETURNING f.receiver_id, f.sender_id, f.id
), cleanup AS (
    DELETE FROM notification n
    USING accepted_friendship af
    WHERE n.friendship_id = af.id AND n.type ='friend_request'
)
INSERT INTO notification (sender_id, receiver_id, friendship_id, type)
SELECT receiver_id, sender_id, id, 'friend_request_accepted' FROM accepted_friendship;

--name: test_user_view:many
-- expect: NN NN ⊤ ⊤ ⊤ ⊤
select * from user_base ub left join user_preference up on true;

--name: test_email:one
-- expect: NN
SELECT '1'::email;

--name: test_escape:one
-- expect: NN
SELECT 'C:\new\table' AS path;


--name: test_range:fetchval
-- expect: NN
SELECT int4range(10, 20);

--name: test_multirange:fetchval
-- expect: NN
SELECT '{[3,7), [8,9)}'::int4multirange;

--name: test_row:one
-- expect: NN
SELECT Row(1,2);

--name: test_dt_comp:one
-- expect: NN
select u from (select ua from user_account ua limit 1) as u;

--name: test_dt_comp2:one
-- expect: NN@public.user_account
select u.ua from (select ua from user_account ua limit 1) as u;

--name: test_composite_checked:one
-- expect: NN@public.user_account
select ua from user_account ua;

--name: test_composite_checked2:one
-- expect: NN@public.user_account
select ua::user_account from user_account ua;

--name: test_cast:one
-- expect: NN@public.user_account
select ua.*::user_account from user_account ua;

--name: test_cast2:one
-- expect: NN@public.user_account
select ua::user_account from user_account ua;

--name: test_cast_coalesce:one
-- expect: NN@public.user_account
select coalesce(ua.*::user_account, null) as user from user_account ua;

--name: test_view:one
-- expect: NN NN
select * from user_base ub;

--name: test_view_comp:one
-- expect: NN@public.user_base
select ub from user_base ub;

--name: test_view_comp2:one
-- expect: NN@public.user_base
select ub::user_base from user_base ub;