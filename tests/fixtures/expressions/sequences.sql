-- a sequence read in FROM: its one row, its columns NOT NULL in the catalog

-- name: sequence_row :many
-- expect: NN NN NN
SELECT s.last_value, s.log_cnt, s.is_called FROM public.users_id_seq s;
