-- sqlforge's pipeline end to end, as the `sqlforge` command runs it (test_forge.py).
-- public.users and app.users have opposite nullabilities: name is NOT NULL in public and
-- nullable in app, email the other way. The engine reads a table where PostgreSQL found it when
-- it prepared the statement, with the path of sqlforge's connection: the generated row type
-- shows which users it read.

-- name: user_contacts :many
-- expect: NN ⊤
-- note: the default path finds public.users
SELECT u.name, u.email FROM users u;
