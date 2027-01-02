# Tests

Sqlforge's pipeline, tested end to end and part by part:

```
.sql files 
-> loader (metadata) 
-> rewrite (:name -> $n) 
-> prepare (PostgreSQL)
-> engine (NULL inference) 
-> codegen
```

Every query lives in a `.sql` file, written as a user writes one for sqlforge. Two kinds of
tests run them:

- **general tests** run every query of every file: each one must load, be rewritten, be
  prepared, and the engine's claims on it must be sound (never contradicted by PostgreSQL's
  rows on random data, nor by its `-- expect:`); how precise they are is not a failure but
  the precision report (section "Precision");
- **specific tests** check one part of the pipeline on their own file: `test_<x>.py` reads
  `fixtures/specific/<x>.sql`. Their queries run the general tests too.

The **fuzzer** generates its queries at run time: the only SQL written in Python.

## Layout

```
tests/conftest.py

  options, the throwaway database, the comparison with the last run, the precision report

precision/

  pg18.json: the precision tests' claims, each commit's (section "Precision")

support/

  the harness:
- corpus.py (reads the .sql files with sqlforge's loader),
- pipeline.py (the Fetcher and the Engine), 
- oracle.py and data.py (PostgreSQL's rows on random data), 
- claims.py, suite.py, db.py;
- tree_writer.py (trees written as PostgreSQL writes them, for the reader's round trips);
- catalog.sql (the harness's own catalog reads)

fixtures/
    <topic>/       
    general queries, by what they exercise: binder, casthint, cmp,    composite, expressions, functions, grammar, public, pz, realistic, review, search_path, session, shadow, store, truth

    app/        
    human-like queries on the user's own schema (db/backend.sql)

    specific/
    one file per specific test

    db/               
    the test database (not queries): schema.sql first, then its optional parts (schema_pg18, schema_fdw), then each file's own schema

  test_loader.py                     general: every file loads
  test_structures.py                 general: every query's rewrite
  test_introspection_fetch.py        general: every query prepares
  test_inference_engine.py           general: the claims against the expectations (precision)
  test_support_claims.py             specific: a claim's verdict against the perfect one (no SQL)
  test_support_precision.py          specific: the precision file's comparison and update (no SQL)
  test_support_witnesses.py          specific: the expectations' witness check and its report (no SQL)
  test_inference_soundness.py        general: the claims hold on the data
  test_tree_nodes.py                 general: every tree reads, each node class as PostgreSQL writes it
  test_expect.py                     general: every expectation against the data
  test_params.py                     specific: the :name rules
  test_extension_tree.py             specific: the sqlforge_tree extension's trees
  test_extension_setop_casts.py      specific: the set operations' casts in the extension's trees
  test_extension_function_columns.py specific: a function in FROM's column types in the extension's trees
  test_tree_reader.py                specific: the reader of PostgreSQL's text, parse and msgspec (no server)
  test_tree_nodefuncs.py             specific: expr_type, each node's type against PostgreSQL's
  test_introspection_stmt.py         specific: introspection's catalog statements
  test_introspection_comparisons.py  specific: the btree comparisons the Fetcher fetches, each one's family and types
  test_introspection_routines.py     specific: the routines the Fetcher fetches, the comparison support functions, the subscript handlers
  test_introspection_builtins.py     specific: the built-ins files against the server, its functions on edge values
  test_tools_pg_builtins.py          specific: the built-ins file's generator, each rule on small C files (no server)
  test_introspection_domains.py      specific: a domain's NOT NULL in TYPES, its own or a domain's under it
  test_introspection_tree.py         specific: the Fetcher's trees, its stops (no extension, another major)
  test_introspection_catalog.py      specific: the catalog's NULL sources
  test_introspection_types.py        specific: every type a statement's tree names is fetched
  test_inference_names.py            specific: name resolution on its own data
  test_inference_four_part_names.py  specific: db.schema.table.column
  test_inference_context.py          specific: Context.substitute (no SQL)
  test_forge.py                      specific: the pipeline as the command runs it
  fuzzer/                the generators and their tests; catalog.sql, their catalog reads
```

All test files sit in `tests/`, prefixed by the part of sqlforge they test
(`test_introspection_*`, `test_inference_*`); only the fuzzer has a folder of its own. The
SQL of a specific test is named after it: `test_introspection_catalog.py` reads
`fixtures/specific/introspection_catalog.sql`, and the objects it needs in the test database
are `fixtures/db/introspection_catalog.sql`.

## A query

```sql
-- name: users_left_profiles :many
-- expect: NN ⊤
SELECT u.id, p.display_name FROM users u LEFT JOIN profiles p ON p.user_id = u.id;
```

A file may start with `-- search_path: a, b`, the search path of its connection. The
comments under a query's name line are its directives:

| directive | meaning |
|---|---|
| `-- expect: NN ⊤` | the answer of a perfect engine, per column: NN never NULL, NUL always NULL, ⊤ maybe NULL, ⊥ no row; `@schema.table` a row of that table, `[...]` an array's elements |
| `-- refused: rewrite` / `prepare` | wrong on purpose: the stage that must refuse it; it runs the general tests up to there |
| `-- requires: pg18` | skipped unless the server has it (pg17, pg18, fdw) |
| `-- params: 1, 'a'` | the values of :p1, :p2... in the data runs (default: drawn by type); parameters named otherwise take them in their order of first use; a comma between quotes is the value's own |
| `-- witness: INSERT ...` | rows that show what the expectation allows and random data miss: one run of the query on the empty data set, after these statements, rolled back (section "How the expectations are written"); may repeat, one run each; empty, the parameters alone |
| `-- witness_params: 1, NULL` | the values of the parameters in the witness runs, as `-- params:` (default: `-- params:`'s, else NULL each); one per `-- witness:`, or one for all |
| `-- unwitnessable: column 2: ⊤ without a NULL` | an outcome the expectation allows that no run of the suite can show (a concurrent transaction, another collation), the note saying why; may repeat |
| `-- note:` | free text |
| `-- source: tasks.sql ListTasks` | the file and the name of the original, for a query adapted from a published project (`realistic/gh_*.sql`) |

A query without `-- expect:` is skipped by the precision test: its expectation is still to
write.

The perfect engine reads the query against the schema and nothing else (not the data, not the
values of the parameters): every constraint as PostgreSQL enforces it (NOT NULL, CHECK,
foreign keys, domains; a NOT NULL that is NOT VALID or NO INHERIT doesn't hold on every row),
what each built-in function and operator does, and the definitions of the user's functions. `@schema.table` holds when every NOT NULL column of the
table is filled: a row read from it, or a row built so (`ROW(1, 'a', NULL, NULL)::fz.acct`). A
query that raises on every run returns no row: ⊥. A note says why when the answer isn't
obvious.

Its answer for a column is the least claim that holds on every run of the query: over every
database the schema allows, every value of the parameters (NULL included), and concurrent
transactions. A DML statement returns what it stores: column defaults and the tables'
triggers included (a superuser's way around them, `session_replication_role`, is outside). The
settings a database or a session may differ in (the database's collation, TimeZone,
DateStyle) are not the schema: an answer that depends on them allows each outcome
(`cmp/targeted::D2`).

A domain's NOT NULL doesn't hold on a column of the domain. PostgreSQL checks it when it casts a
value to the domain, and the NULL of an empty scalar subquery that is of the domain already is
stored unchecked (CREATE DOMAIN's documentation, Notes): `INSERT INTO pz.t2 (id, b, n) VALUES
(1, 1, (SELECT n FROM pz.t2 WHERE false))` stores a NULL in `n`, a `pz.nnint`
(`pz/bench::bench_026`).

A trigger is no constraint. It never saw the rows stored before it was created (pg_restore loads
the data first), nor those written while it was disabled: a SELECT may read a value the trigger
would have rewritten (`public/human_existing::he_coalesce_equal_empty`).

A file is read by sqlforge's loader, and each query rewritten by sqlforge's driver rewrite
(`:name` becomes `$1`, `$2`... numbered by first use): what PostgreSQL prepares is exactly
what sqlforge would send. `-- params:` gives the values of `:p1`, `:p2`... in that order,
whatever numbers the rewrite gives them.

Some topic folders hold queries written in a special form:

- `truth/`: each constant condition P is three queries, `SELECT 1 AS c WHERE P`,
  `... WHERE NOT (P)` and `... WHERE (P) IS NULL`. The query of PostgreSQL's value of P
  returns its one row (expect NN), the two others none (expect ⊥). A volatile condition has
  no expectation; an expression that is no boolean is one value query, `SELECT P AS c`. A
  condition that follows a setting has several values: the query of each expects NN
  (`casts::cases_cast_030`: a date's text follows DateStyle).
- `realistic/gh_*.sql`: 190 queries of 15 projects published on GitHub under the MIT or the
  Apache 2.0 licence, adapted to this database on 2026-12-23. Their structure is the project's
  (its joins, WITH queries, functions and parameters), their tables and columns are ours. A
  file's header names each project, its commit, its licence and its copyright; `-- source:`
  the original of each query, where the project names them.
- `specific/params.sql`: `-- rewrite:` is the text the driver must write (`\n` a line break),
  `-- error:` the driver's error on a query it refuses. Its tables are `VALUES` lists, so that
  each rule also runs the general tests.

## How the general tests check a query

1. **loader** (`test_loader.py`): every file of `fixtures/` but `db/` loads.
2. **rewrite** (`test_structures.py`): the rewritten text, each `$n` written back as its
   `:name`, is the query as written. A `-- refused: rewrite` query must be refused.
3. **prepare** (`test_introspection_fetch.py`): PostgreSQL prepares the rewritten query on its
   file's search path, as introspection's Fetcher does. A `-- refused: prepare` query must be
   refused.
4. **precision** (`test_inference_engine.py`): the Engine reads the prepared statement; its
   claims are judged against `-- expect:` on what the expectation writes (`NN` checks the
   nullability, `NN@fz.acct` also the table, `NN[NN]` also the elements). An unsound claim
   fails; a sound one passes, perfect or a gap of the precision report (section
   "Precision"). A query whose expectation has another number of columns than the statement
   fails.
5. **soundness** (`test_inference_soundness.py`): whatever the expectation, no claim may be
   contradicted by PostgreSQL's rows on the random data sets: NN with a NULL returned, NUL
   with a value, ⊥ with a row, `@table` with a value that is no row of the table (one of its
   NOT NULL columns NULL), and the same on array elements.
6. **expectations** (`test_expect.py`): each `-- expect:` itself, whatever the engine
   answers, on both sides (section "How the expectations are written"): an expectation the
   data contradicts is wrong, and so is one that allows an outcome no run shows (with the
   default seed), unless the query declares it `-- unwitnessable:`. A witness that fails,
   or makes its query fail, fails too.
7. **the tree** (`test_tree_nodes.py`): the `sqlforge_tree` extension's tree of every query
   reads into `sqlforge/tree`'s nodes (msgspec refuses a field a class lacks, and a field
   without a default that the text lacks). Over all the trees, each node class declares the
   fields PostgreSQL 18 writes, in its order (a range table entry: its kind's), and every
   class is met: a class no tree holds is not declared. Every tree hashes: the nodes are
   frozen, and a frozen node hashes only if each of its fields' values does (a list field
   would not), so a tree can be a dict's key. Two writings of one expression (the two
   `t.r` of `NULLIF(t.r, t.r)`) are equal nodes with one hash: the reader leaves out the
   fields PostgreSQL's `equal()` ignores (equalfuncs.c), among them where each was written.

PostgreSQL is the judge in 5 and 6 (`support/oracle.py`). Each query runs on every data set
inside one probe query that reads each output column once (NULL seen, a value seen, a value
that is no row of the claimed table, and the same on an array's elements). Its `$n` are bound
to literals of their types, NULL one time in four, the same literal at every occurrence of a
parameter. A query that fails on a data set (a cast, a division) teaches nothing there. A
statement that modifies data (INSERT, UPDATE, DELETE, MERGE, or one in a WITH) is read as the
probe's own WITH query, its WITH queries before it (PostgreSQL runs those at a statement's top
only), in a transaction rolled back: the data set stays as loaded.

## Precision

A failure means an unsound claim, or a part that broke (a file that doesn't load, a query
PostgreSQL rejects, the engine crashing...); an answer that is sound but not the perfect one
is a gap, counted in the precision report at the end of the run (the user's rule,
2026-12-17).

Three tests judge the claims against an expectation: `test_inference_engine.py` (every
query), `test_introspection_catalog.py` (the nullability of a table's column) and
`test_inference_four_part_names.py`. Per column, a claim sits in a lattice: ⊥ (no row)
below NN and NUL, both below ⊤ (`support/claims.py`, `judge`):

| the claim against the expectation | verdict | e.g. (expectation, claim) |
|---|---|---|
| equal | perfect | NN, NN |
| above it | a gap: `⊤ where sharper` | NN, ⊤ |
| | a gap: `a row where none` | ⊥, NN (the query returns no row) |
| | a gap: `table or elements` | NN@fz.acct, NN; NN[NN], NN[⊤] |
| below or beside it | unsound: the test fails | ⊤, NN; NN, NUL; NN@fz.acct, NN@pz.t |

A query is unsound if one of its columns is, else it is its first gap in that order. A gap
of a query the engine didn't analyse (every column ⊤) is named by its status, `unsupported`:
the statement's own query isn't read (a part the engine doesn't read inside it, a DML WITH
query or a grouping-sets subquery, is answered by the query around it, and the rest is read).
Each test records its verdict and its claims (`record_property`, also in the
JUnit report's properties), and the end of the run counts them in a table, a column per
group (core, functions, all): the queries judged, the perfect ones and their share
(`precision`), the gaps by kind, the unsound ones.

The precision tests' claims are kept in `precision/pg18.json` (`pg<major>`), left
uncommitted for now (the user, 2026-12-17): each `make precision` rewrites it. Its
`"run on"` names the commit the claims were measured on, `"with uncommitted changes"` when
`sqlforge/` or `tests/` differed from it (a file can't name the commit that holds it: it
names its parent, the changes being the commit's own); its `"claims"`, one line per query,
its test's node id and its claims. A run compares its claims with it, column by column on
the same lattice (`claims.compare`). A change is a signal, never a failure (the user's rule,
2026-12-17: "it's a signal, not a fail"); the section "precision against
tests/precision/pg18.json" shows them, one line per query
(`less precise  app/alice/chess::profile: NN ⊤ → ⊤ ⊤`):

- **less precise** than recorded (a column above its recorded claim or beside it, a table or
  elements lost, another number of columns), listed first: it is fixed, or recorded and
  explained in the commit's message (a soundness fix may honestly turn NN into ⊤); a loss
  left unrecorded shows again at every run;
- **more precise**, listed; **new** (not in the file yet), counted;
- **dropped**: an entry `--precision-update` removes, listed.

`--precision-update` rewrites the file from the run, losses included: the claims of the
queries it judged; the entries of the tests it deselected (`-k`, `-m`) and of the files it
didn't collect, kept; those of a test gone from a file it collected, or that judged nothing
(skipped), dropped. A run that stopped, or where a test errored, records nothing.
`make precision` (the Makefile at the project root) runs the three precision tests alone
with `--precision-update`, in about 15 s: the report, then the file rewritten.

## How the expectations are written, and how far to trust them

The precision report is as right as its yardstick: a wrong `-- expect:` makes its query's
verdict wrong. Each column has one right answer (section "A query"): the least claim of the
lattice that holds on every run, what abstract interpretation calls the best abstraction of
the column's values (Cousot and Cousot, POPL 1979). No program finds it for every query:
whether `SELECT 1 AS c WHERE P` returns a row on some database is the satisfiability of P,
undecidable for SQL (Trakhtenbrot's theorem). The SQL standard's "known not nullable" rules
(ISO/IEC 9075-2, 4.13) and the type generators' (sqlx, sqlc) are rules of thumb, not that
answer. The expectations come from two places:

- `truth/` (1,461 queries): PostgreSQL's own value of each constant condition P. P's three
  queries split its outcomes (true, false, NULL: the partition of SQLancer's Ternary Logic
  Partitioning, Rigger and Su, OOPSLA 2020), so exactly one of them returns its row. Exact,
  as long as P depends on no setting.
- the other 4,024 (4,363 on 2026-12-23): written by hand, by Claude (an LLM) in 2026-12,
  each a short proof from the schema and PostgreSQL's rules, with a note when the answer
  isn't obvious.

To write one:

1. derive each column from `fixtures/db/` and PostgreSQL's rules; when unsure, read
   PostgreSQL's source (`REL_18_STABLE`) rather than guess;
2. for each outcome the claim allows, find a database where PostgreSQL gives it: a NULL and a
   value for ⊤, a row for NN or NUL. If none can exist, the claim is too loose: take the
   sharper one;
3. for each outcome it excludes, say why nothing gives it (a constraint, an operator, a
   default, a trigger), in a `-- note:` when it isn't obvious;
4. run `test_expect.py`: its data sets look for what step 3 missed, and it names each
   outcome of step 2 no run showed. Write the database of step 2 as a `-- witness:` (the
   rows, inserted into the empty data set; `-- witness_params:` for the parameters), or
   correct the claim.

A claim has two sides, and `test_expect.py` checks both:

- what it excludes (NN: a NULL; NUL: a value; ⊥: a row; `@schema.table`: a NULL in a NOT NULL
  column; `[...]`: such an element) is refuted by a single example. `test_expect.py` looks
  for one on the random data sets, as Guagliardo and Libkin validated a semantics of SQL
  against PostgreSQL (VLDB 2017), and fails when it finds one; it finds one only if the data
  hold it (6 data sets of 0 to 6 rows a table, by default). This side is never proved: it
  rests on the reasoning of step 3.
- what it allows (⊤: a NULL and a value; NN, NUL: a row; the same on elements) is proved by
  a single run that shows it, the way a static analysis is measured against what its program
  does when run (Sui et al., ICSE 2020). An expectation too loose (⊤ where NN is right) would
  turn a better engine's right claim into an "unsound" failure, and count a loose engine as
  perfect. `test_expect.py` records each allowed outcome no run showed: on the data sets
  every query runs on, then on its witnesses, then on more random data sets (up to 30 in
  all, for the queries still missing one). With the default seed it fails on any left, but
  those the query declares `-- unwitnessable:` (an outcome only a concurrent transaction or
  another setting gives: no run of the suite can show it); another seed draws other rows,
  and there the end of the run only lists them ("expectations without a witness").
- DML runs on the data too, as the probe's WITH query in a transaction rolled back (section
  "How the general tests check a query"). A data-modifying WITH inside a WITH query is
  refused by PostgreSQL; none of the corpus has one.

How accurate they are, after the review of 2026-12-17. Two random samples of the
hand-written expectations were drawn; each expectation was hidden, derived again from the
schema, then compared, and every disagreement was settled on PostgreSQL 18's source:

| sample | queries | wrong | wrong, 95 % interval (Wilson) |
|---|---|---|---|
| any hand-written expectation | 100 | 1 | 1.0 % (0.2 to 5.4 %) |
| a function call and a ⊤ column | 40 | 3 | 7.5 % (2.6 to 19.9 %) |

Each kind of error found was then searched for over the whole corpus:

| search | queries | wrong |
|---|---|---|
| `public/dml_statements.sql`, every expectation | 136 | 49 |
| elements written `[⊤]` | 98 | 6 |
| a LEFT JOIN along a NOT NULL foreign key | 5 | 2 (one of them DML) |
| `session/functions_ops.sql`, user operators | 9 | 1 |
| a setting: collation, time zone, date style | 16 | 1 (`cmp/targeted::D2`) |
| `public/dml_selects.sql`, every expectation | 88 | 0 |
| an anti-join (`LEFT JOIN ... WHERE x IS NULL`) | 21 | 0 |
| INTERSECT | 20 | 0 |
| a SELECT calling a built-in that keeps a NULL, with a ⊤ column | 56 | 0 |
| `truth/`: one row per condition, its three queries on the same P | 492 | 0 |

The DML file's were written for the tables of an older suite and kept on today's schema:
RETURNING gives a column an INSERT leaves out as its default, a column an UPDATE sets as its
new value, a column a trigger rewrites as rewritten; three INSERTs into `orders` always fail.
All 58 were corrected; every one but D2 was too loose, the side no test checks.

So before the review about 1 in 100 hand-written expectations was wrong (up to 1 in 20),
each able to flip its query's verdict; the errors of every kind found are corrected. What
may be left sits where nothing checks: the ⊤ claims and elements of function calls, and
DML. The review's annotator was of the same kind as the expectations' (an LLM): it catches
slips, not a misconception both share. PostgreSQL alone is an independent judge, and it
judges one side.

Then every allowed outcome was looked for (2026-12-17). Of the 5,485 expectations run on
data, 755 allowed an outcome the 6 default data sets never showed; 30 data sets left 406,
running DML 294. Each of those got a witness, or a proof that the outcome can't happen:
23 expectations were too loose and are corrected, their proof in their note (a NOT NULL
foreign key in a FULL JOIN or a scalar subquery, a domain's CHECK, a trigger, constant
arrays, `count(*) ... OFFSET 1`, a user operator's body, `JSON_OBJECTAGG`'s NULL key, an
aggregate of NULLs only). 6 outcomes in 5 queries are declared unwitnessable: four need a
concurrent transaction (READ COMMITTED's re-check, a foreign-key check's newer snapshot),
one a database collated C. So both sides are now checked by PostgreSQL, but for those six,
and the excluded side only as far as the data reach.

Then every expectation was audited (2026-12-23) for the side the data sets hardly reach, what it
excludes, in four ways:

- each of the 4,173 hand-written ones was derived again from the schema;
- each query ran on random databases made for it, 1.5 million in all. Their values are the
  query's own constants, JSON keys and dates, and those next to them; they hold what the data
  sets above never do: a NULL in a column of a NOT NULL domain, rows older than their table's
  trigger, arrays with other bounds or two dimensions, unbounded ranges, a database collated C,
  other settings;
- each hand-written query ran again a few changes away from a database where it returns rows, its
  witness or a random one, 255,000 in all: a value changed, to NULL first, a row added or
  taken away. This reaches the long joins and the narrow filters, where random rows give nothing;
- the 1,884 queries that read no table, most of `truth/`, ran under 40 settings, one by one.

Five of the 5,634 were wrong, each found in two of these ways or more, and are corrected:

| query | was | is | what the expectation missed |
|---|---|---|---|
| `realistic/functions::funcs_068` | NN NN | NN ⊤ | `payload ? 'items'` is true for the JSON array `["items"]` too, whose `-> 'items'` is NULL |
| `public/features::fn_160` | NN | ⊤ | the same, with `meta ? 'lang'` |
| `pz/bench::bench_026` | NN NN | NN ⊤ | a column of a NOT NULL domain can hold a NULL |
| `public/human_existing::he_coalesce_equal_empty` | NUL | ⊤ | a trigger says nothing of the rows already stored |
| `truth/casts::cases_cast_030_false` | ⊥ | NN | a date's text follows DateStyle |

Every hand-written expectation that excludes something was tried on 30 databases or more where its
query returns rows; a ⊥, on 240 or more, none of which gave a row. That is no proof, only no
counterexample. The 190 queries of `realistic/gh_*.sql`, written the same day, went through the
second and the third way too.

## The test database

`support/suite.py` loads `fixtures/db/` once per session, statement by statement:
`schema.sql` first (it drops and recreates the shared schemas), then `schema_pg18.sql` and
`schema_fdw.sql`, then the other files, each creating its own schema. A file whose first line
is `-- requires: x`, and a statement under such a line, is skipped unless the server has `x`
(`pg17`, `pg18`, `fdw`); a statement under `-- may_fail:` may fail (the catalog's histories
try every way to store a NULL).

- `schema.sql`: tests_claude's schemas, one per purpose (its header lists them);
- `backend.sql`: the user's own schema (`public` and `foo`), on which `app/` is written;
- `introspection_catalog.sql`: schema `cm`, the catalog's NULL sources, built as a real
  database gets them (constraints added, dropped, NOT VALID, NO INHERIT, inheritance,
  partitions, identity, domains, typed tables, views, foreign tables);
- `introspection_stmt.sql`: schema `intro`, the edge cases of the catalog statements (domains
  over domains, arrays, composites and ranges, a range type and its multirange, enums, views,
  a sequence, a dropped column);
- `introspection_comparisons.sql`: schema `intro_cmp`, a btree family of the user's over
  int (its operators `<<<`, `<<=`, `===`, `>>=`, `>>>`), a second family holding
  PostgreSQL's own int operators, the negator of `===` (`!==`, its `<>`) and the negator of
  `<<<` (`~~~`, no comparison); a composite type `pt` whose five comparison operators are
  in two btree families, `first_ops` (created first, the lower OID) and `second_ops` (its
  default class's);
- `introspection_routines.sql`: schema `intro_fn`, a user's functions (strict or not, each
  volatility, one with none written), a procedure, aggregates over a strict and a non-strict
  transition function, with and without an initial state, one with a final function, one
  whose moving-aggregate implementation starts with no state where its plain one starts
  from 0 (`moving_sum`), the same with its moving implementation forced on every frame
  (`forced_sum`); a
  composite type `pt` whose comparisons are in two btree families, `lax_ops` (created first)
  with a comparison support function that takes a NULL as equal to any value, and
  `strict_ops` (its default class's) with a strict one;
- `inference_names.sql`: schema `zz_names`, tables whose names collide with their columns;
- `extension_tree.sql`: schema `tree_ext`, a table with an identity and a default, a view,
  and three tables whose INSERT a rule rewrites (DO ALSO, DO INSTEAD, DO INSTEAD NOTHING);
- `parser_tables.sql`: the tables of `grammar/node_kinds.sql`;
- `rewritten_nodes.sql`: schema `tree_nodes`, the views of `grammar/rewritten_nodes.sql` (one
  WITH CHECK OPTION, one with a computed column), whose statements get nodes only the
  rewriter adds;
- `tree_mapping.sql`: schema `tree_map`, the tables of `expressions/tree_mapping.sql` and
  `expressions/types_and_rows.sql`, where PostgreSQL's tree numbers or casts in ways the
  engine must follow: a dropped column and a composite type's dropped attribute (the next
  ones keep their numbers), varchar columns (relabelled text), a child table whose parent
  gained a column after it (their attributes numbered apart), a dropped last column and a
  dropped middle one (`ROW(...)::t` holds a NULL constant there).
- `setop_casts.sql`: schema `setop_casts`, the types and tables of
  `specific/extension_setop_casts.sql` and `expressions/setop_casts.sql`, a set operation's
  arm of another type than its column: a user's implicit casts whose function returns NULL
  (between two enums, between two row types) or NULL from some values only, a domain over
  text, inheritance on three levels with a column added to the top after (a row read as an
  ancestor's is converted by name), and a view whose set operation needs a cast.
- `domain_rows.sql`: schema `domain_rows`, the types and table of
  `expressions/domain_rows.sql`: a domain over a row type and a table with a column of each,
  the domain and its base. PostgreSQL reads the domain with its base's row layout, so a
  value of the domain cast to its base keeps its fields beside a row of the base, in a CASE
  or a UNION.
- `domain_casts.sql`: schema `domain_casts`, for `expressions/domain_casts.sql`,
  `expressions/node_types.sql` and `test_introspection_domains.py`: a domain NOT NULL, a
  domain over it, a domain with a CHECK, a table to cast from, and a function whose OUT
  parameters make a record (one of them a row).
- `user_eq.sql`: schema `user_eq`, for `session/user_equality.sql` and
  `expressions/compared_values.sql`: a user's `=` that NULLIF, `CASE x WHEN v` and IS
  DISTINCT FROM run when the search path finds it, one true on a NULL (int and text), one
  never true (a domain over int: `d = d` is false), and a case-insensitive collation
  (`'a' = 'A'` under it). The operators take types the harness's own queries never
  compare, so the data sets read the same with `user_eq` on the search path.
- `rows_added_attribute.sql`: schema `rows_added`, the view of
  `expressions/rows_added_attribute.sql`: it stores `ROW(1, 2)::pt`, and `pt` gains an
  attribute after it. The view keeps its two arguments, and PostgreSQL fills the third
  attribute with NULL.
- `boolean_truths.sql`: schema `truths`, for `expressions/boolean_truths.sql`: a view of
  `pz.t` with a NULL test, a boolean column and a CASE on it, and two domains over boolean,
  one NOT NULL.
- `lax_btree.sql`: schema `lax_btree`, for `expressions/operators.sql`: a btree family of the
  user's over int whose `<#` isn't strict and is true on a NULL, so the executor calls it on
  a NULL side: a btree comparison is strict by its function, not by its family.
- `volatile_operators.sql`: schema `volatile_ops`, for `expressions/volatile_operators.sql`:
  a user's operators on volatile functions, which draw from a sequence (of four calls in a
  row three answer true, one false), so that two reads of one expression give two answers.
- `set_returning_calls.sql`: schema `srf_ops`, for `expressions/set_returning_calls.sql`: a
  user's operator `###` whose strict function returns a set (`a ### b` gives `a` to `b`),
  which the executor runs as a set-returning call beside the select list's other ones.
  PostgreSQL ships no such operator.
- `unread_parts.sql`: schema `unread`, for `expressions/unread_parts.sql`: a view whose query
  the engine can't plan yet (a ROLLUP), read as a query it can't: every column maybe NULL.

The random data sets (`support/data.py`, `--datasets`, `--seed`) fill the base tables of the
schemas `support/suite.py` lists (not `cm`: its rows are what its queries read). Each table
gets 0 to 6 rows drawn from small pools of edge values: NULL wherever a column allows it,
empty strings and arrays, arrays holding NULL, composites with every field NULL, JSON null,
empty ranges, infinity, -infinity and NaN. Foreign keys point at rows that exist; a row
PostgreSQL rejects is drawn again, then dropped. Each table draws from a generator of its
own, so adding a table leaves the other tables' data as it was. The harness's own catalog
reads are `support/catalog.sql`. A witness runs on the empty data set: every one of those
tables emptied, the others (`cm`, `tree_ext`, `data.FIXED`'s) as `fixtures/db/` loads them.
Built data sets (every nullable column NULL, or none, one row a table, eight) were tried
for the witnesses on 2026-12-17: 30 random ones witnessed more, they were left out.

## The specific tests

- `test_params.py`: the `:name` rule of the driver (a colon starts a parameter when a name
  follows it and it is not glued to the end of a value or to a subscript's `[`; strings,
  comments and quoted names hold none; `::` and `:=` are tokens of their own), the names it
  refuses (`$1`, the generated function's own parameters, Python keywords), and the
  parameters written against the rule, which PostgreSQL must refuse.
- `test_tree_reader.py`: the reader on nodes of its own, with no server: the Cython parse
  (`sqlforge/tree/_reader.pyx`) cuts a text into dicts, lists and texts, and msgspec makes
  them into the nodes' classes, each token by its field's type (its own `read` does what
  `sqlforge.tree.read` does for PostgreSQL's classes). Random trees written by an independent
  writer (`support/tree_writer.py`, PostgreSQL's `outToken`, `outDatum`, lists and bitmapsets)
  read back as themselves; a string field is its text whatever it looks like (`true`, `.5`,
  `null`, `<>`, `""`, a backslash, fullwidth digits); a tree the classes don't describe (an
  unknown node or field, a missing field, a value of another type, an unknown enum value or
  word: what a server of another PostgreSQL version could send) or one too deep is a
  `TreeError`. Malformed text (cut, unbalanced, corrupted) isn't tested: the extension's
  text is always one node as PostgreSQL writes it, and the reader has no check for what
  PostgreSQL never writes (the user, 2026-12-16).
- `test_tree_nodefuncs.py`: `expr_type` (`sqlforge/tree/nodefuncs.py`) against PostgreSQL's
  `exprType` (`nodeFuncs.c`), on `specific/tree_nodefuncs.sql` and schema `tree_nodefuncs`.
  Each statement is prepared once, and two things are read by its name: its tree (the
  extension's) and `pg_prepared_statements.result_types`, which PostgreSQL computes as
  `exprType` of each column of that same tree (`PlanCacheComputeResultDesc`: the select
  list, or a DML statement's RETURNING; the protocol would send a domain's base type
  instead). Each column is named after the node at its top (`opexpr`, `sublink_exists`: the
  class in lower case, a suffix after `_` for the variants), which the test checks, and its
  `expr_type` must be PostgreSQL's type; but `ARRAY(SELECT ...)`'s is None, its array type
  being the catalog's (`pg_type.typarray`, which sqlforge doesn't fetch). The nodes never at
  a column's top have their type in the test's table, every one of their class in the
  statement: a named argument (`secs => 1`) its parameter's, double precision; a
  CaseTestExpr the CASE operand's (bigint), or the element an array cast reads (integer);
  `'[1]' FORMAT JSON` json; a JSON behavior its expression's (`transformJsonBehavior`): a
  DEFAULT cast to RETURNING's type at analysis (bigint), a NULL an int4 NULL constant cast at
  run time (integer, though the function returns text), ERROR none (None); an identity's
  NextValueExpr, ON CONFLICT's InferenceElem and `SET p.a = 1`'s FieldStore their column's;
  `SET (a, b) = (SELECT ...)`'s MULTIEXPR SubLink record; `WHERE CURRENT OF` boolean. Every
  class of `nodes.py` is checked in one of the two, or is no expression (`exprType` has no
  case for it: Query, TargetEntry, CaseWhen...), whose `expr_type` is None. `exprType`'s
  other nodes never reach the tree: SubPlan, AlternativeSubPlan and PlaceHolderVar are the
  planner's, CoerceToDomainValue is in a domain's CHECK only, the rewriter replaces every
  SetToDefault.
- `test_extension_tree.py`: `sqlforge_tree` (pgext/) on `tree_ext`, by the prepared
  statement's name (`Db.tree` prepares, then reads). A statement gets the
  query whose result is its own: the statement itself, or a DO INSTEAD rule's query, never a
  DO ALSO rule's; no tree (NULL) for a statement that is no query (DO INSTEAD NOTHING, a
  utility statement, an empty text); a name no statement has is an error, never NULL. The
  tree is the analysis the prepare kept, never made again: a table the prepare found through
  its search path stays that table once the search path changes. Its oracle is PostgreSQL's
  own print of what the prepare keeps (`debug_print_rewritten`, on the throwaway database
  only: it writes the server log): the extension's text must be found there as is.
- `test_extension_setop_casts.py`: a set operation's arms as the planner reads them, with
  the casts it puts on them, which `sqlforge_tree` writes into the tree (each
  SetOperationStmt with `lcasts` and `rcasts`, one expression per column: what the
  planner's `generate_setop_tlist` builds, the arm's column read as a Var, or a leaf's
  constant itself, cast where its type isn't the set operation's, relabelled where its
  collation isn't). On `specific/extension_setop_casts.sql`, arm by arm and column by
  column: a user's cast (enums, row types), a built-in one, a domain relabelled, both arms
  relabelled (a constant relabelled in place is a constant of the new type), a child's row
  converted, an array's elements cast, an `ARRAY(SELECT ...)` arm and arms of the column's
  type (no cast), a nested EXCEPT (its output cast, read as Vars of varno 0, not its arms),
  a set operation in a WITH query, a sublink, a view, and one without columns. On every
  corpus statement with a set operation: the tree is the query PostgreSQL prints (the same
  oracle as `test_extension_tree.py`) once the casts are left out, and each arm's column
  is of the column's type, over a Var of the arm (its range table index and column
  number, 0 for a nested set operation) or the leaf's constant, cast only where the arm's
  type isn't the column's. `opfuncid` is left out of that comparison: the prepare fills it
  after the print where the rewriter left 0 (a recursive WITH's SEARCH and CYCLE).
- `test_introspection_stmt.py`: each catalog statement of `introspection/stmt.py` on schema
  `intro`: `TYPES` gives every type of the database once (the Fetcher fetches them all), a
  domain over a domain is read down to its first non-domain base, an array of a
  domain brings its element, ranges carry their subtype, a relation's row type its
  relation's OID (the tree's `relid`), a dropped column is gone, an enum
  without values has no row, `pg_prepared_statements` keeps a result's declared (domain)
  types where the protocol sends their bases, and on PostgreSQL 18 a NOT NULL that is NOT
  VALID or NO INHERIT leaves the column nullable.
- `test_introspection_comparisons.py`: the btree comparisons the Fetcher fetches
  (`BTREE_COMPARISONS`), each read in one btree family as `get_op_index_interpretation`
  reads them, on schema `intro_cmp`: every operator a btree family holds once, and every
  operator no family holds whose negator is a family's `=`, as that family's `<>`; no
  other (an operator whose negator is a `<`, LIKE, `+`, a GIN operator, `box =`: strict,
  but in no btree family); each read in one of its families, with its strategy there, and
  with its own two types (a `<>` with its negator's, the same), which are the operator's
  in every family. An operator held by several families is read in the one of smallest
  OID, PostgreSQL's tie-break (`get_ordering_op_properties`): int4's `=` in `integer_ops`
  (the user's `also_ops` holds it too), text's `=` in `text_ops` (not `text_pattern_ops`),
  `pt`'s in `first_ops`, the lower numbered, though `second_ops` is its default class's.
- `test_introspection_routines.py`: what the Fetcher fetches of the routines, on schema
  `intro_fn`: every function, aggregate and window function of `pg_proc` once, no procedure;
  a function's strictness and volatility (a user's without a word: called on NULLs and
  volatile, PostgreSQL's defaults); an aggregate's transition function, whether its state
  starts with no value, its final function, each a function of the fetch, and the same
  three of its moving-aggregate implementation (none without an inverse transition
  function); a window
  function as a record of its own. Each btree family's comparison support function, per
  pair of types, once, and one for every pair an operator of the family compares: an
  operator in two families has one in each (`pt`'s `<`, `lax_ops`' not strict). A type's subscript handler (an array's, jsonb's, point's; none for
  text or a row type), and the class it gives the type: an array by PostgreSQL's test (an
  element type and `array_subscript_handler`), a base type with a handler of its own
  (`jsonb`, `point`, `name`), or one without; `record[]`, a pseudo-type, is an array by the
  same test. Whether a subscripted type's handler fetches strictly (arrays, `record[]`,
  `jsonb`, `point`, `name`). And the server's major version.
- `test_introspection_builtins.py`: the built-ins files of the server's major
  (`sqlforge/introspection/builtins/`, the generated one and the hand one,
  `tools/README.md`) against the server: every entry a built-in of its table's kind (a
  function, one that isn't strict for `NULL_WHEN`, an aggregate, a window function, a
  subscript handler), each routine named as `regprocedure` writes it (the generated file's
  comments, the hand file's signatures), no routine of the hand file's `MAYBE_NULL`
  (`icu_unicode_version()`, NULL without ICU) in a table saying never NULL, no aggregate both
  in the files and decided by its catalog parts, the files of every supported major. Each
  function the files say is never
  NULL is called on the fuzzer's edge values (`fuzzer/values.py`, 4 calls a function drawn
  by `--seed`), when it isn't volatile and the harness writes its argument types: a NULL
  fails; each `NULL_WHEN` function with NULL arguments now and then, its NULL
  the rule's. A polymorphic function's call is checked to be of it (its tree's `funcid`):
  another function of its name may take the types drawn. A call PostgreSQL refuses (an
  edge value out of a function's domain) checks nothing. No `NEVER_NULL` function takes an
  `internal` argument (none is read). Each `AGGREGATES` entry, on edge values too, is NULL
  as its rule says over no row, over a row of values, over a row with one argument NULL or
  all, and over a moving frame of those rows (`ROWS BETWEEN 1 PRECEDING AND CURRENT ROW`:
  its moving-aggregate implementation); its call checked by its tree's `aggfnoid`. Each of
  the rules that PostgreSQL can tell apart was checked to fail on a wrong one (on no row or
  never; on no row or no value at an argument); the others are alike in PostgreSQL (a NULL
  key or array raises).
- `test_tools_pg_builtins.py`: the generator (`tools/pg_builtins.py`) on a small C file
  written as PostgreSQL writes its functions (fmgr.h's call info and macros, elog.h's
  ereport), read by libclang (the `libclang` package of the dev group): each rule's case, a
  write, a write of false, `++` and `|=`, an argument's isnull, another call info's, a
  hand-over as first and last argument, to a function no file defines, a write after an
  error report (dead), after a warning, after an ordinary call, after a label a goto
  reaches, nested in a statement after the error, in a constant `if`'s branch not taken,
  in a `case` and in the next one, in a switch after the error (dead: its cases are reached
  through it), a loop left by a break, a call through a pointer, the call info stored, a
  cycle of hand-overs (none writing, or one, whichever is read first); a definition's hash;
  the bki reader. Each rule of the generator broken on purpose fails one of these cases (18
  mutants, 2026-12-26).
- `test_introspection_domains.py`: `TYPES`' `notnull` on schema `domain_casts`: a domain
  declared NOT NULL, a domain over it (NOT NULL through it, as PostgreSQL collects a
  domain's constraints down its chain: `load_domaintype_info`), a domain with a CHECK
  only, a base type.
- `test_introspection_types.py`: every type a corpus statement names, its tree's included
  (each expression's type, as PostgreSQL's `exprType` reads it: `sqlforge/tree/nodefuncs.py`),
  is in the Fetcher's register, so the engine finds each value's shape (the Fetcher
  fetches every type: this guards that, should it fetch fewer); `tree_types` (the
  harness's, `support/pipeline.py`) and `expr_type` on a tree of the server.
- `test_introspection_tree.py`: the Fetcher on `specific/extension_tree.sql`: each statement
  gets the extension's tree, in order, none for a statement that is no query; a database
  without the extension (created from `template1` on the throwaway container) stops sqlforge
  with the way to install it; a server of a major sqlforge doesn't read stops it too, both
  versions named (the server made unsupported: `SUPPORTED_MAJORS` patched to `{17}`).
- `test_introspection_catalog.py`: on each column of `cm`, the engine claims NN exactly when
  no row can hold a NULL there (its expectation). A foreign table's NOT NULL is assumed, as
  the planner does. Its known gaps are the precision report's (section "Precision"), each
  named by a note on its query.
- `test_support_claims.py`: `support/claims.py`'s verdict, perfect, each gap's kind or
  unsound, on a table of expectations and claims.
- `test_support_precision.py`: the precision file's rules, in pytest sessions of their own
  (`pytester`) with this suite's `conftest.py` and `support/` and made-up precision tests: a
  first run records nothing, `--precision-update` writes the file and its `"run on"`, a
  loss, a gain, a new query and a test gone are listed while the run passes, an update
  under `-k` keeps the deselected entries, an errored run records nothing.
- `test_inference_names.py`: one query per rule of PostgreSQL's name resolution (its note says
  what PostgreSQL reads), checked on `zz_names`' own data sets, where every value column holds
  values no other column holds (`a.x` is 100 + id, `b.y` 200 + id...): a column read from the
  wrong table, column or level shows as a claim the data contradict.
- `test_inference_four_part_names.py`: `catalog.schema.table.column` and `.*`, which
  PostgreSQL accepts for the current database only (hence the database name
  `sqlforge_tests`): each claim against its expectation (section "Precision"), and sound on
  the data.
- `test_inference_context.py`: `Context.substitute` gives what `bdd.let` gives, on every
  Boolean function of 3 variables, on both dd backends.
- `test_forge.py`: `Blacksmith.forge` on `specific/forge.sql`, connected with two search paths:
  `public.users` and `app.users` have opposite nullabilities, so the generated row type shows
  which table the engine read.

## The fuzzer

`fuzzer/` holds seeded generators; `--fuzz` queries each (default 25), the same queries for
the same `--seed`. sqlforge rewrites them, PostgreSQL drops those it rejects (a generator out
of step with the database fails when it loses more than 9 in 10), and the engine's claims on
the others are checked on the data sets, as the soundness test does.

The suite keeps one seed (`--seed 0`), so it draws the same queries at each run: a failure
comes from the code, never from a new query, but it looks for no new bug. `make fuzz` does:
`--seed random` draws a new seed at each run, for the queries and the rows, `--fuzz 200`
eight times as many queries. The end of the run shows its seed, and `make fuzz SEED=<seed>`
runs the same ones again. A failure there may be older than the change being tested: run the
same seed on the commit before it. Such a run isn't compared with the last one, nor saved as it.

- `test_generators.py` runs: `general` and `general_casts` (the evaluator's differential
  fuzzer over pz), `notebook` (a pool of expressions reused across a scope), `functions` and
  `function_calls*` (calls of built-in and user functions, shadowing names; `functions` also
  puts a set-returning call on `t1.arr` beside a window function, a GROUP BY, a window key or
  another call, since random rows put a NULL `arr` beside a filled one), `predicates`,
  `casts`, `stored` and `composites` (stored rows and composites of fz), `rv_rows`, `rv_types`
  and `row_merges` (rows, casts and type resolution), `shop_scopes` and `shop_users` (rows
  travelling through scopes), `rules` (the simplification rules' patterns over cmp), `trees*`
  (composite trees, arrays over FROM items, aggregates and windows), and `dml*` (DML statements,
  alone or as WITH queries a SELECT reads: the engine reads no DML yet, and the SELECT's claims
  must hold).
- `test_functions.py`: the built-in functions the corpus calls, on random edge values
  (`values.py`): the engine's claim must allow PostgreSQL's result.
- `test_truth.py`: generated constant conditions (IN / ANY / ALL tables, coerced row fields,
  random conditions): the engine must allow PostgreSQL's outcome.
- `test_names.py`: the names generator's queries on `zz_names`' own data sets.

## The functions group

The engine reads a call, an operator and a cast that runs a function by its function's
strictness (`pg_proc.proisstrict`) and, called, by the built-ins file
(`sqlforge/introspection/builtins/`, `tools/README.md`): a function the file doesn't list, a
user's among them, may return NULL from values. The group keeps the queries whose answer
depends on that knowledge apart. A test is in the `functions` group
when its query calls a function, runs with user operators on its search path (`ext_ops`,
`ext_shadow`, `user_eq`), or casts to a type with a user cast function (`ext.pair`), and so are the
fuzzer's function tests. The summary at the end of a run counts the failures of each group,
and the precision of each (section "Precision").

## Running

From the project folder, `make test`, which runs:

```sh
uv run pytest tests -p no:cacheprovider -q --tb=no -rN
```

`make fuzz` runs the fuzzer alone, on new queries each time (section "The fuzzer").
`make precision` runs the three precision tests and rewrites their file (section
"Precision"); `make lint` runs ruff format, ruff check and pyright on `sqlforge/` and
`tests/` (pyproject.toml's `include`).

Without `--dsn`, the suite starts a throwaway PostgreSQL container
(`sqlforge-tests-pg18-<pid of pytest>`, a free port of 127.0.0.1, database `sqlforge_tests`,
data in RAM, no autovacuum) and removes it at the end. Its image is PostgreSQL 18 with the `sqlforge_tree`
extension, built once from the project folder:

```sh
docker build --pull -t sqlforge-postgres:18 pgext
```

`--image` names another one.
Each run has its own container, so runs side by side don't meet; a run that crashed leaves its
container, which the next run removes once that pytest is gone (labels `owner=sqlforge-tests`
and `sqlforge-tests.pid`). `--dsn` takes a database of its own,
named `sqlforge_tests` (its schemas are dropped and recreated). `--seed`, `--datasets` and
`--fuzz` set the random data and the generated queries (`--seed random`: new ones).

A failure is an unsound claim or a part that broke; the engine's open gaps are the precision
report's (section "Precision"): `make precision` lists each claim that changed since its
file was last written, then rewrites it. The end of a run lists what changed since
the last run of the same branch on the same server version (`.pytest_cache/`): report those
changes, not the raw count. The `functions` marker sets apart the tests that need knowledge of
functions (`-m "not functions"` for the core only).
