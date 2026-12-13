-- the three examples of NEXT_SESSION.md, 6.3: facts about other rows, read by the BDD design
-- experiment (witness or copy). E1: aggregates over the same rows share their fact. E2: every
-- element NULL. E3: two facts about the same member, read together (the correlation copies keep)

-- name: design_e1_shared_aggregates :many
-- expect: NN NN
SELECT max(t1.a), min(t1.a) FROM pz.t1 GROUP BY t1.b HAVING max(t1.a) IS NOT NULL;

-- name: design_e2_all_elements_null :many
-- note: no row has a set: the elements' witness is true (v5's copy, let(b_a) & row, could not give NUL)
-- expect: ⊤[NUL]
SELECT array_agg(t1.a) FROM pz.t1 WHERE t1.a IS NULL;

-- name: design_e3_same_member :many
-- note: the WHERE keeps a or c set on each member; a copy keeps it on the copied member, a witness per field would not
-- expect: NN
-- note: a witness per field: "a or c set" can't hold across the two (DECISIONS.md, phase 1)
SELECT coalesce(v.a, v.b) FROM unnest(ARRAY(SELECT ROW(t1.a, length(t1.c))::pz.pair FROM pz.t1 WHERE t1.a IS NOT NULL OR t1.c IS NOT NULL)) AS v(a, b);

-- name: design_e3_fields_alone :many
-- expect: ⊤ ⊤
SELECT v.a, v.b FROM unnest(ARRAY(SELECT ROW(t1.a, length(t1.c))::pz.pair FROM pz.t1 WHERE t1.a IS NOT NULL OR t1.c IS NOT NULL)) AS v(a, b);
