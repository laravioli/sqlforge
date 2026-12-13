-- requires: fdw
-- Foreign tables (file_fdw, superuser). Loaded when the server has file_fdw; otherwise the queries
-- marked `-- requires: fdw` are skipped.
-- A foreign table's NOT NULL is assumed, like a remote constraint mirrored by postgres_fdw.
CREATE EXTENSION IF NOT EXISTS file_fdw;
CREATE SERVER IF NOT EXISTS sqlforge_test_files FOREIGN DATA WRAPPER file_fdw;
CREATE FOREIGN TABLE fz.ft (id int NOT NULL, name text NOT NULL)
    SERVER sqlforge_test_files OPTIONS (program 'printf "1,a\n2,b\n"', format 'csv');
CREATE FOREIGN TABLE fz.ft_raw (id int, name text)
    SERVER sqlforge_test_files OPTIONS (program 'printf "1,a\n,\n"', format 'csv');
