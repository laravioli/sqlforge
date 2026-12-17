-- built-in functions (rules from evaluation/functions.py) and a qualified user function
-- written for the functions / aggregates / windows / arrays update; every answer was checked
-- against PostgreSQL's rows on random data sets (see the report)

-- name: b_lower_upper :many
-- expect: NN ⊤
SELECT lower(u.name), upper(u.email) FROM users u;

-- name: b_where_lower :many
-- expect: NN
SELECT u.email FROM users u WHERE lower(u.email) = :p1;

-- name: b_concat :many
-- expect: NN
SELECT concat(u.email, 'x') FROM users u;

-- name: b_concat_ws_null :many
-- expect: NUL
SELECT concat_ws(NULL, u.name) FROM users u;

-- name: b_concat_ws :many
-- expect: NN
SELECT concat_ws(',', u.email) FROM users u;

-- name: b_length :many
-- expect: NN ⊤
SELECT length(u.name), length(u.bio) FROM users u;

-- name: b_array_length :many
-- expect: ⊤
SELECT array_length(p.tags, 1) FROM products p;

-- name: b_cardinality :many
-- expect: NN
SELECT cardinality(p.tags) FROM products p;

-- name: b_now_random :many
-- expect: NN NN
SELECT now(), random();

-- name: b_lower_range :many
-- expect: ⊤
SELECT lower(t.nr) FROM ext.t t;

-- name: b_upper_text :many
-- expect: NN
SELECT upper(t.s2) FROM ext.t t;

-- name: b_substring_int :many
-- expect: NN
SELECT substring(t.s2, 1, 2) FROM ext.t t;

-- name: b_substring_regex :many
-- expect: ⊤
SELECT substring(t.s2, 'a.') FROM ext.t t;

-- name: b_date_part_year :many
-- expect: NN
SELECT date_part('year', o.placed) FROM orders o;

-- name: b_date_part_month :many
-- expect: ⊤
SELECT date_part('month', o.placed) FROM orders o;

-- name: b_date_trunc :many
-- expect: NN
SELECT date_trunc('day', o.placed) FROM orders o;

-- name: b_to_char :many
-- expect: ⊤
SELECT to_char(o.placed, 'YYYY') FROM orders o;

-- name: b_abs_nullable :many
-- expect: ⊤
SELECT abs(u.age) FROM users u;

-- name: b_abs_where :many
-- expect: NN
SELECT abs(u.age) FROM users u WHERE u.age IS NOT NULL;

-- name: b_regexp_match :many
-- expect: ⊤[NN]
-- note: NULL without a match; a pattern without parenthesized groups gives the whole match, never NULL, as the one element
SELECT regexp_match(u.name, 'a') FROM users u;

-- name: b_regexp_match_where :many
-- expect: NN[NN]
-- note: a pattern without parenthesized groups gives the whole match, never NULL, as the one element
SELECT regexp_match(u.name, 'a') FROM users u WHERE regexp_match(u.name, 'a') IS NOT NULL;

-- name: b_format_null :many
-- expect: NUL
SELECT format(NULL, u.name) FROM users u;

-- name: b_num_nulls_variadic_null :many
-- expect: NUL
SELECT num_nulls(VARIADIC NULL::int[]);

-- name: b_num_nulls :many
-- expect: NN
SELECT num_nulls(u.bio, NULL) FROM users u;

-- name: b_md5_null :many
-- expect: NUL
SELECT md5(NULL);

-- name: b_coalesce :many
-- expect: NN
SELECT coalesce(u.email, '') FROM users u;

-- name: b_split_part :many
-- expect: NN
SELECT split_part(u.name, ' ', 1) FROM users u;

-- name: b_left_bio :many
-- expect: NN
SELECT left(u.bio, 3) FROM users u WHERE u.bio IS NOT NULL;

-- name: b_round_price :many
-- expect: ⊤
SELECT round(p.price, 1) FROM products p;

-- name: b_round_where_price :many
-- expect: NN
SELECT round(p.price, 1) FROM products p WHERE round(p.price, 1) > 0;

-- name: b_extract_epoch :many
-- expect: NN
SELECT extract(epoch FROM o.placed) FROM orders o;

-- name: b_extract_month :many
-- expect: ⊤
SELECT extract(month FROM o.placed) FROM orders o;

-- name: u_qualified :many
-- expect: NUL
SELECT ext.uf_strict(NULL);
