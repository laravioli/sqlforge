-- the engine's claim on each column of the catalog's NULL sources (db/introspection_catalog.sql): NN
-- exactly when no row can hold a NULL there (the ideal of the case, its expect). A NULL
-- actually stored is read by the general soundness test on the same queries.

-- name: not_null_c1_a :many
-- note: NOT NULL
-- expect: NN
-- witness: INSERT INTO cm.c1 VALUES (1)
SELECT a FROM cm.c1;

-- name: no_constraint_c2_a :many
-- note: no constraint
-- expect: ⊤
-- witness: INSERT INTO cm.c2 VALUES (1)
SELECT a FROM cm.c2;

-- name: primary_key_c3_a :many
-- note: PRIMARY KEY
-- expect: NN
-- witness: INSERT INTO cm.c3 VALUES (1)
SELECT a FROM cm.c3;

-- name: composite_primary_key_c4_a :many
-- note: composite PRIMARY KEY
-- expect: NN
-- witness: INSERT INTO cm.c4 VALUES (1, 2)
SELECT a FROM cm.c4;

-- name: composite_primary_key_c4_b :many
-- note: composite PRIMARY KEY
-- expect: NN
-- witness: INSERT INTO cm.c4 VALUES (1, 2)
SELECT b FROM cm.c4;

-- name: unique_only_c5_a :many
-- note: UNIQUE only
-- expect: ⊤
-- witness: INSERT INTO cm.c5 VALUES (1)
SELECT a FROM cm.c5;

-- name: identity_always_c6_a :many
-- note: IDENTITY ALWAYS
-- expect: NN
-- witness: INSERT INTO cm.c6 (b) VALUES (1)
SELECT a FROM cm.c6;

-- name: identity_by_default_c7_a :many
-- note: IDENTITY BY DEFAULT
-- expect: NN
-- witness: INSERT INTO cm.c7 DEFAULT VALUES
SELECT a FROM cm.c7;

-- name: serial_c8_a :many
-- note: serial
-- expect: NN
-- witness: INSERT INTO cm.c8 DEFAULT VALUES
SELECT a FROM cm.c8;

-- name: set_not_null_later_c9_a :many
-- note: SET NOT NULL later
-- expect: NN
SELECT a FROM cm.c9;

-- name: not_valid_null_kept_c10_a :many
-- note: NOT VALID, NULL kept
-- expect: ⊤
-- witness: INSERT INTO cm.c10 VALUES (1)
-- requires: pg18
SELECT a FROM cm.c10;

-- name: not_valid_then_validate_c11_a :many
-- note: NOT VALID, then VALIDATE
-- expect: NN
-- requires: pg18
SELECT a FROM cm.c11;

-- name: drop_not_null_c12_a :many
-- note: DROP NOT NULL
-- expect: ⊤
-- witness: INSERT INTO cm.c12 VALUES (1)
SELECT a FROM cm.c12;

-- name: check_a_is_not_null_only_c13_a :many
-- note: CHECK (a IS NOT NULL) only
-- note: a known gap: introspection reads NOT NULL constraints, not CHECK constraints
-- expect: NN
-- witness: INSERT INTO cm.c13 VALUES (1)
SELECT a FROM cm.c13;

-- name: not_null_domain_column_c14_a :many
-- note: NOT NULL domain column
-- expect: ⊤
-- witness: INSERT INTO cm.c14 VALUES (1)
SELECT a FROM cm.c14;

-- name: inherited_not_null_p15_a :many
-- note: inherited NOT NULL
-- expect: NN
-- witness: INSERT INTO cm.p15 VALUES (1)
SELECT a FROM cm.p15;

-- name: inherited_not_null_k15_a :many
-- note: inherited NOT NULL
-- expect: NN
-- witness: INSERT INTO cm.k15 VALUES (1)
SELECT a FROM cm.k15;

-- name: no_inherit_child_holds_null_p16_a :many
-- note: NO INHERIT, child holds NULL
-- expect: ⊤
-- witness: INSERT INTO cm.p16 VALUES (1)
-- requires: pg18
SELECT a FROM cm.p16;

-- name: no_inherit_child_holds_null_k16_a :many
-- note: NO INHERIT, child holds NULL
-- expect: ⊤
-- witness: INSERT INTO cm.k16 VALUES (1)
-- requires: pg18
SELECT a FROM cm.k16;

-- name: no_inherit_no_child_c17_a :many
-- note: NO INHERIT, no child
-- expect: NN
-- witness: INSERT INTO cm.c17 VALUES (1)
-- requires: pg18
SELECT a FROM cm.c17;

-- name: no_inherit_child_dropped_p18_a :many
-- note: NO INHERIT, child dropped
-- expect: NN
-- witness: INSERT INTO cm.p18 VALUES (1)
-- requires: pg18
SELECT a FROM cm.p18;

-- name: not_null_on_the_child_only_p19_a :many
-- note: NOT NULL on the child only
-- expect: ⊤
-- witness: INSERT INTO cm.p19 VALUES (1)
SELECT a FROM cm.p19;

-- name: not_null_on_the_child_only_k19_a :many
-- note: NOT NULL on the child only
-- expect: NN
-- witness: INSERT INTO cm.k19 VALUES (1)
SELECT a FROM cm.k19;

-- name: grandchild_inherits_not_null_g20_a :many
-- note: grandchild inherits NOT NULL
-- expect: NN
-- witness: INSERT INTO cm.g20 VALUES (1)
SELECT a FROM cm.g20;

-- name: grandchild_inherits_not_null_p20_a :many
-- note: grandchild inherits NOT NULL
-- expect: NN
-- witness: INSERT INTO cm.p20 VALUES (1)
SELECT a FROM cm.p20;

-- name: two_parents_k21_a :many
-- note: two parents
-- expect: NN
-- witness: INSERT INTO cm.k21 VALUES (1)
SELECT a FROM cm.k21;

-- name: two_parents_p21b_a :many
-- note: two parents
-- expect: ⊤
-- witness: INSERT INTO cm.p21b VALUES (NULL), (1)
SELECT a FROM cm.p21b;

-- name: partitioned_p22_a :many
-- note: partitioned
-- expect: NN
-- witness: INSERT INTO cm.p22 VALUES (1, 1)
SELECT a FROM cm.p22;

-- name: partitioned_p22_1_a :many
-- note: partitioned
-- expect: NN
-- witness: INSERT INTO cm.p22_1 VALUES (1, 1)
SELECT a FROM cm.p22_1;

-- name: attach_a_partition_holding_null_p23_a :many
-- note: ATTACH a partition holding NULL
-- expect: NN
-- witness: CREATE TABLE cm.p23_w PARTITION OF cm.p23 FOR VALUES FROM (0) TO (10); INSERT INTO cm.p23 VALUES (1, 1)
SELECT a FROM cm.p23;

-- name: default_partition_p24_a :many
-- note: default partition
-- expect: NN
-- witness: INSERT INTO cm.p24 VALUES (1, 7)
SELECT a FROM cm.p24;

-- name: default_partition_p24_d_a :many
-- note: default partition
-- expect: NN
-- witness: INSERT INTO cm.p24 VALUES (1, 7)
SELECT a FROM cm.p24_d;

-- name: add_column_not_null_default_c25_a :many
-- note: ADD COLUMN NOT NULL DEFAULT
-- expect: NN
SELECT a FROM cm.c25;

-- name: add_column_nullable_c26_a :many
-- note: ADD COLUMN, nullable
-- expect: ⊤
-- witness: INSERT INTO cm.c26 VALUES (1, 1)
SELECT a FROM cm.c26;

-- name: dropped_column_before_c27_a :many
-- note: dropped column before
-- expect: NN
SELECT a FROM cm.c27;

-- name: dropped_column_before_c27_b :many
-- note: dropped column before
-- expect: ⊤
-- witness: INSERT INTO cm.c27 VALUES (1, 2, 3)
SELECT b FROM cm.c27;

-- name: generated_stored_not_null_c28_a :many
-- note: generated STORED NOT NULL
-- expect: NN
-- witness: INSERT INTO cm.c28 VALUES (1)
SELECT a FROM cm.c28;

-- name: generated_virtual_not_null_c29_a :many
-- note: generated VIRTUAL NOT NULL
-- expect: NN
-- witness: INSERT INTO cm.c29 VALUES (1)
-- requires: pg18
SELECT a FROM cm.c29;

-- name: typed_table_of_type_c30_a :many
-- note: typed table OF type
-- expect: NN
SELECT a FROM cm.c30;

-- name: typed_table_of_type_c30_b :many
-- note: typed table OF type
-- expect: ⊤
-- witness: INSERT INTO cm.c30 VALUES (2, 'x')
SELECT b FROM cm.c30;

-- name: view_v31_a :many
-- note: view
-- expect: NN
-- witness: INSERT INTO cm.c31 VALUES (1)
SELECT a FROM cm.v31;

-- name: materialized_view_m32_a :many
-- note: materialized view
-- expect: NN
-- witness: INSERT INTO cm.c32 VALUES (1); REFRESH MATERIALIZED VIEW cm.m32
SELECT a FROM cm.m32;

-- name: foreign_table_not_null_assumed_f33_a :many
-- note: foreign table NOT NULL (assumed)
-- expect: NN
-- requires: fdw
SELECT a FROM cm.f33;

-- name: foreign_table_not_null_not_valid_f39_a :many
-- note: foreign table NOT NULL NOT VALID
-- expect: ⊤
-- witness: ALTER FOREIGN TABLE cm.f39 OPTIONS (SET program 'printf ,a')
-- requires: fdw, pg18
SELECT a FROM cm.f39;

-- name: unlogged_not_null_c35_a :many
-- note: unlogged NOT NULL
-- expect: NN
-- witness: INSERT INTO cm.c35 VALUES (1)
SELECT a FROM cm.c35;

-- name: composite_column_not_null_c36_r :many
-- note: composite column NOT NULL
-- expect: NN
SELECT r FROM cm.c36;

-- name: update_copy_attempts_c37_a :many
-- note: UPDATE / COPY attempts
-- expect: NN
SELECT a FROM cm.c37;

-- name: no_inherit_then_inherit_p38_a :many
-- note: NO INHERIT then INHERIT
-- expect: NN
-- witness: INSERT INTO cm.p38 VALUES (1)
-- requires: pg18
SELECT a FROM cm.p38;

-- name: no_inherit_then_inherit_k38_a :many
-- note: NO INHERIT then INHERIT
-- expect: NN
-- witness: INSERT INTO cm.k38 VALUES (1)
-- requires: pg18
SELECT a FROM cm.k38;
