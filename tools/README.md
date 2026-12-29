# The built-ins files: what they are, how they are made, how they stay right

What PostgreSQL 18's built-in routines do with NULL where no catalog column says it, in
two files beside each other in `sqlforge/introspection/builtins/`:

- `pg18.py`, **generated** by `tools/pg_builtins.py` from PostgreSQL's own C source, in
  every published release of the major: the routines that never return NULL from values;
- `pg18_hand.py`, **read by hand** where the generator's rules can't decide, each entry
  tied to the C code it was read from, which the generator checks at each run.

```sh
make builtins        # pg18.py from the releases in tools/postgres.sha256: what holds in all
```

## 1. What the files say

Their main fact, which no catalog column has: **called, this function never returns
NULL.** A strict function is never called with a NULL argument (the executor gives NULL
without calling it), so for it this reads "NULL exactly when an argument is".

| file | table | says |
|---|---|---|
| `pg18.py` | `NEVER_NULL` | called, never NULL: each function the rules read so |
| `pg18.py` | `NEVER_NULL_WINDOW_FUNCTIONS` | the same for window functions: `row_number`, `rank`... |
| `pg18.py` | `NEVER_NULL_SET_RETURNING` | a set-returning function of one value per row whose rows are never NULL: `generate_series`, `regexp_split_to_table`, `jsonb_object_keys`... |
| `pg18_hand.py` | `NEVER_NULL` | called, never NULL, though their code sets isnull: `concat`, `num_nulls`, the JSON builders |
| `pg18_hand.py` | `MAYBE_NULL` | left out of `pg18.py`, though the rules read them never NULL: a NULL only a server built without one of the build's libraries returns, `icu_unicode_version()` without ICU |
| `pg18_hand.py` | `NULL_WHEN` | not strict: NULL exactly when one (`any_of`) or each (`all_of`) of these arguments is: `concat_ws`, `format`, `array_cat`... |
| `pg18_hand.py` | `AGGREGATES` | NULL over no row (`on_no_row`), or when no row has a value at these arguments (`on_no_values`): `avg`, `sum` over a lax step, `string_agg`, `array_agg`, the JSON aggregates |
| `pg18_hand.py` | `WINDOW_FUNCTIONS` | `FRAME_ROW` (`first_value`), `PARTITION_ROW` (`ntile`), `ROW_OR_DEFAULT` (`lag(x, n, d)`) |
| `pg18_hand.py` | `FETCH_STRICT` | the subscript handlers whose fetch is strict: `a[i]` is NULL when `a` or `i` is |
| `pg18_hand.py` | `SET_RETURNING` | a set-returning function the generator can't read, its rows in a tuplestore or of a row type: the columns none of its rows has NULL (`jsonb_each`'s key and value, `jsonb_array_elements`, `pg_get_keywords`) |

`Builtins.load(18)` reads both into one view, by OID.

- **A routine in neither file may return NULL from values.** The files only ever add
  precision. A user's or an extension's routine is never in them.
- **A VARIADIC array written as such** (`concat(VARIADIC a)`) adds its own NULL, whatever
  the files say: the engine's rule, for every function that isn't strict.
- **An aggregate the catalog decides isn't in them:** no final function and a strict
  transition function never NULL (`max`, `count`, `bool_and`): the engine reads its parts
  in `pg_aggregate`. One source per aggregate: the generator fails on a hand entry the
  catalog decides.
- **One file per major, true in each of its published releases.** A built-in's OID is
  fixed within a major; its C code isn't: a minor release may fix a function (18.6 made
  the combine functions of parallel aggregation return a real NULL). So the generator
  reads every published release, each built as the Debian server is (section 5), and keeps
  what holds in all: a server runs one of them.
- **Only what a query can call:** a function with an argument of type `internal` (the
  combine functions, the planner's support functions, the index methods' handlers) is
  never read. No query gives it a value: only a function returning `internal` makes one,
  and such a function takes one.
- **A routine is named as `regprocedure` writes it**, `concat_ws(text,"any")`: the
  generated file's comments, the hand file's signatures.

## 2. The technique

**The compiler's own reading of PostgreSQL's C, through libclang.** It is how libpg_query,
the library pglast is built on, reads PostgreSQL's source to find functions and follow
their calls (`scripts/extract_source.rb`: the definitions by cursor kind, the calls, the
transitive closure).

- **Which C files:** those ninja links the postgres executable from (`ninja -t query
  src/backend/postgres`: its objects and static libraries), 864 on REL_18_7, of them
  those whose text names the call info (`PG_FUNCTION_ARGS`, `FunctionCallInfo`): 193. A
  file that doesn't defines no function taking one; one naming it through an alias would
  only leave its functions unread, so "may". Each is parsed whole, its headers with it:
  that parse is most of a run's time.
- **With which flags:** each file's own compile command, from meson's
  `compile_commands.json`, as clangd and clang-tidy read them. A file that doesn't parse
  without an error fails the run.
- **The catalog:** the build's `postgres.bki`, genbki.pl's reading of `pg_proc.dat`,
  `pg_aggregate.dat` and `pg_type.dat`, the rows initdb loads: each built-in's OID, kind,
  strictness, C symbol (`prosrc`), an aggregate's parts, the types' names. No server is
  needed; `test_introspection_builtins.py` checks the files against one.
- **Why not patterns:** a first prototype read the C with regular expressions. It missed a
  call info handed as a first argument (`date_part`, NULL on infinity, came out listed) and
  took `PG_GETARG_INT32(0)` for a hand-over. libclang sees the code after the preprocessor:
  `PG_RETURN_NULL()` is an assignment to `fcinfo->isnull`, a call names the declaration it
  calls, and `ereport(ERROR, ...)` ends with an `if` clang folds to a constant.

## 3. The rules

A C function returns NULL only by setting `isnull` on its call info (`FunctionCallInfo`,
the `fcinfo` of `PG_FUNCTION_ARGS`): the caller sets it to false, and reads it after the
call. For each built-in C function (`prolang` internal, a function or a window function,
not set-returning, no `internal` argument), the generator decides whether that can happen,
in each build. Every rule errs toward "may":

1. **A write.** A live statement assigns `X->isnull` (X the call info) anything but the
   constant false, increments it, or takes its address. `X->args[i].isnull` is an
   argument's, not the call's.
2. **A hand-over.** A live call passes X itself as an argument to a function the parsed
   files define: that function is read with that parameter as its call info (a static one
   within its unit, a header's static inline one too).
3. **What can't be followed is "may":** X passed to a function no parsed file defines, to
   a call through a pointer (`FunctionCallInvoke`, `fn_addr`), or anything else done with X
   itself (stored, cast, compared, returned).
4. **Dead code is the one exception.** In a block, what follows a statement that never
   completes is skipped, up to the next statement that is or holds a label (a `goto` or a
   `case` reaches it; the cases of a switch inside it are reached through that switch
   only). A statement never completes when it is an `ereport` or `elog` at a constant
   level of ERROR or above (both end with `if (<constant>) pg_unreachable()`),
   `pg_unreachable()`; a labeled statement, a block, or a `do { } while` without a
   `break` or `continue` of its own, that ends with one; an `if` whose constant condition
   takes such a branch, the other holding no label. No other path reasoning: a write left
   counts.

       ereport(ERROR, (errcode(ERRCODE_DIVISION_BY_ZERO), errmsg("division by zero")));
       PG_RETURN_NULL();    /* keep compiler quiet: dead, int4div is never NULL */

5. **A cycle of hand-overs** may only if one of its functions does by its own code (a least
   fixed point).
6. **Not read, so "may":** the SQL built-ins and the C ones in shared libraries (plpgsql's
   handler, the encoding conversions), unless a hand entry reads them.

The same reading decides a function that isn't strict: no write reachable at all is never
NULL whatever its arguments (`array_append`). Any other is a hand entry, or may.

**A set-returning function** of one value per row (`proretset`, its result no row type) is
read the same way for its rows (`never_null_rows`): a call that returns NULL while the set goes
on is a NULL row (`SRF_RETURN_NEXT_NULL`, `unnest(anyarray)`'s NULL element). Two differences:

- **The set's end:** in a block, a write that follows `isDone = ExprEndResult` ends the set,
  no row: `SRF_RETURN_DONE`'s `PG_RETURN_NULL()`.
- **A tuplestore:** a function whose code, or one it hands the call info to
  (`InitMaterializedSRF`), names `SFRM_Materialize` puts its rows in a tuplestore, with NULLs
  of their own (`nulls[i]`), which its call info doesn't carry: may. So does a row type's
  rows, never read: `jsonb_each`, `jsonb_array_elements` and `pg_get_keywords` are the hand
  file's `SET_RETURNING`, each column read in its worker (their `as_text` flag is a constant
  of the caller's, which a rule without path reasoning can't follow).

## 4. What is read by hand

`sqlforge/introspection/builtins/pg18_hand.py`, a table per kind. Each entry names its
routine by OID and signature, its rule, the C functions it was read from with the
SHA-256 of each one's text (signature to closing brace, its first 16 hex digits; one per
text read, separated by spaces, where the releases differ: `array_cat` gained an error
report in 18.7), and why. A text holds its `#ifdef` branches: each is read. The generator
checks, in each build:

- the OID is the routine of its signature, of the table's kind (function, aggregate,
  window function; a set-returning function for `SET_RETURNING`, a function returning no set
  for the others);
- its own C function is among those read, an aggregate's transition and final functions
  (and those of its moving-aggregate implementation, which a window whose frame head moves
  runs instead: `aggmtransfn`, `aggminvtransfn`, `aggmfinalfn`);
- **each body's hash is one recorded:** a body that changed fails the run until the entry
  is read again (all the builds' changes listed at once), so a hand fact can't outlive the
  code it was read from. A function read may take no call info (`array_exec_setup`, which
  installs the check that makes a NULL subscript give NULL): every function of a file the
  generator reads is hashed, and one in a file it doesn't read fails the run.

Argument positions count from 0, an aggregate's being its own (`string_agg(x, d)`: x is 0).

## 5. How to generate it

`make builtins` builds the image of `tools/Dockerfile`, then runs the generator in it on
the repository: it writes `sqlforge/introspection/builtins/pg<major>.py`.

- **The inputs, pinned:** each published release of the major, in `tools/postgres.sha256`:
  a tag's source tarball (a tag, never a moving branch) with its SHA-256, a line each in
  `sha256sum`'s own format, which the image's build checks with `sha256sum -c`; Debian
  trixie's clang 19, its libclang and Python bindings; this repository's generator and
  hand file. The same inputs give a byte-identical file.
- **Each release built as the Debian server is** (`DEBIAN` in the Dockerfile): what the
  Debian server's build enables where it changes the postgres executable's C code
  (`pg_config --configure` on `postgres:18`): libxml, ICU, OpenSSL, lz4, zstd, GSSAPI,
  LDAP, PAM, systemd, SELinux, libcurl, libnuma, liburing. Left out, as they don't: the
  procedural languages and the JIT provider (shared libraries of their own), NLS
  (messages), dtrace (probes). Without libxml the XML functions are stubs that raise, which
  the rules would read as never NULL: this build reads the real ones. A server built with
  fewer libraries gets an error where one is missing, never a NULL, but for the hand
  file's `MAYBE_NULL`: `icu_unicode_version()` is NULL without ICU, and nothing else was
  (a build of each release with no optional feature, until 2026-12, differed only there).
- **The steps, in the image's build:** each tarball downloaded and checked, unpacked, the
  build set up (`CC=clang-19 meson setup`), and only the files it generates made (those
  `ninja -t inputs src/backend/postgres` lists that are neither a source nor an object:
  the catalog's headers and `postgres.bki`, the grammars, `fmgrtab.c`...): libclang reads
  the C, nothing is compiled. About 40 seconds a release. **Then the run:** `python3 -m
  tools.pg_builtins --resource-dir <clang's> --libclang <libclang-19> --out-dir
  sqlforge/introspection/builtins /builds/*`, 36 seconds a build on one core (REL_18_7's
  Debian build; `--jobs`, the number of processes, defaults to the cores). It prints
  each claim that some build reads never NULL and another maybe, with those builds: what
  the review of the diff reads.
- **Outside the image** the generator runs as well, on meson builds set up with
  `CC=clang`, their generated files made: `python -m tools.pg_builtins --resource-dir
  $(clang -print-resource-dir) --out-dir <dir> <build>...` (libclang: the bindings' own by
  default). On Fedora's clang 22 it gave the image's file but for its header (REL_18_7,
  one build). Fedora's minimal perl lacks `FindBin`, which the header generators need
  (`perl-FindBin`).

**The output is deterministic:** sorted by OID, one routine a line with its signature as a
comment, pglast's header (the releases read, the author, the licence, the copyright), no
date.

## 6. How a new file is checked, before it is committed

1. **The known cases**, in the generator, checked on the file at each run. Maybe NULL:
   `icu_unicode_version` (NULL without ICU), `to_char`, `extract(month ...)`, `date_part`,
   `->`, `->>`, `timestamp_time`, `jsonb_int4`, `path_add`, `array_length`,
   `lower(anyrange)`. Never NULL: `int4pl`, `int4div`, `textcat`, `lower(text)`, `textlike`,
   `numeric_add`, `int4_numeric`, `timestamptz_date`, `now`, `arraycontains`. A NULL row:
   `unnest(anyarray)`, `jsonb_array_elements_text`; none: `generate_series(int, int)`,
   `generate_series(bigint, bigint, bigint)`, `jsonb_object_keys`, `regexp_split_to_table`.
   Any difference fails the run.
2. **The hand entries' checks** (section 4).
3. **`tests/test_introspection_builtins.py`** on the server: every entry is a built-in of
   its table's kind (`NULL_WHEN`'s not strict), named as `regprocedure` writes it, no
   aggregate is both in the files and decided by the catalog, every supported major has its
   files. Each function of `NEVER_NULL` the harness can call (not volatile, its argument
   types among the fuzzer's edge values: infinity, NaN, `''`, `'{}'`, a JSON `null`, an
   empty range...) is called on edge values, and a NULL fails; each of `NULL_WHEN` is
   called with NULL and non-NULL arguments, and its NULL must be the rule's; each of
   `AGGREGATES` runs over no row, a row of values, a row with one argument NULL or all, and
   a moving frame of those rows, and its NULL must be the rule's. No `NEVER_NULL` function
   takes an `internal` argument.
4. **`tests/test_tools_pg_builtins.py`**: each rule on small C files written as PostgreSQL
   writes them (a write, `++`, `|=`, another call info's isnull, a hand-over as first and
   last argument, a write after an error report, after an ordinary call, after a label
   that follows one, nested after it, a call through a pointer, a cycle of hand-overs...),
   and the bki reader. Each rule broken on purpose fails one of them.
5. **The diff with the file it replaces,** read like code. A function moving from maybe to
   never NULL is checked against its C; one moving the other way is explained (a changed
   body, a fixed rule).
6. **The full suite and a fuzz run,** as for any commit.

## 7. Hygiene

- **The generated file is never edited by hand.** A wrong entry is fixed in a rule or in
  the hand file, then the file is generated again.
- **A doubt is "may":** an unread function, a construct the rules don't follow, a unit
  that doesn't parse (that one fails the run).
- **A soundness failure traced to the file** becomes a known case in the fix's commit.
- **The generator is versioned with sqlforge,** with its own tests.

## 8. When to regenerate

- **A new minor release of a supported major:** its line in `tools/postgres.sha256`, then
  `make builtins`:

  ```sh
  curl -sL https://codeload.github.com/postgres/postgres/tar.gz/refs/tags/REL_18_8 -o REL_18_8.tar.gz
  sha256sum REL_18_8.tar.gz >> tools/postgres.sha256
  ```

  A release can only take a claim away, never add one. The run fails on
  each hand entry whose code the release changed, until its new text is read and its hash
  added beside the others. Each claim it takes away is read in that release's commits.
- **A change of the generator's rules or of a hand file:** regenerate every supported
  major's file.
- **A soundness failure traced to the file:** section 7.
- **Not** when the engine changes: the file doesn't depend on it.

A server of a minor newer than the file's newest release gets the file as it is. Between
18.0 and 18.7 no release changed a claim on a function a query can call; the only change
was the combine functions' (18.6), which take `internal`.

## 9. A new major

`pg<N>_hand.py` first, from the previous major's: each entry's OID and signature checked
against the new catalog, each body read again (the generator fails on every hash until
then). Then `pg<N>.py` from each published release of that major, beside the others; the
major joins `SUPPORTED_MAJORS` only with its files (a test checks that every supported
major has them). The image's options are checked against that major's Debian build. The
diff with the previous major's file is read: functions added and removed, OIDs reassigned.
