--name: select_user:one
-- expect: NN NN NN NN NN NN NN
SELECT ua.*
FROM user_account AS ua
WHERE ua.id = :user_id;

--name: select_worst:one
-- expect: NN ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤ ⊤
SELECT *
FROM foo.worst
LIMIT 1;


--name: select_worst_table:one
-- expect: NN ⊤
SELECT *
FROM foo."worst-table"
LIMIT 1;