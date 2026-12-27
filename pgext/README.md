# sqlforge_tree

sqlforge reads the tree PostgreSQL itself builds for each of your statements. This
extension gives it that tree: one function, `sqlforge_tree(name)`, returns the query
PostgreSQL prepared for a statement (parsed, analysed and rewritten: views inlined,
defaults filled in, rules applied), as PostgreSQL writes it. It adds two things PostgreSQL
computes but doesn't keep in the tree, as PostgreSQL's own functions build them:
- the casts on a set operation's arms (UNION, INTERSECT, EXCEPT) of another type than the
  result's column, which its planner adds, written next to the set operation;
- the column types of a function in FROM (`FROM jsonb_each(j)`, `FROM f()` of a RETURNS
  TABLE function), which its parser works out again at each use (`expandRTE`), written
  in the function's `funccoltypes`. PostgreSQL fills that field only from a column
  definition list (`AS t(a int, b text)`), whose types it is then; the list's other
  fields, `funccolnames` among them, stay as PostgreSQL writes them.

It only reads: nothing runs, nothing is written, nothing goes to the server log.

Install it on the server sqlforge introspects, in each database sqlforge connects to.

## Requirements

- PostgreSQL 18, the version sqlforge reads.
- A superuser, once per database, to run `CREATE EXTENSION`: PostgreSQL lets only a
  superuser create a C function.
- A server you can add files to. Managed services (Amazon RDS, Google Cloud SQL, Azure,
  Supabase...) don't accept custom C extensions: point sqlforge at a self-hosted copy of
  your schema instead, a local Docker container for example.

## With Docker

### An image of your own (recommended)

The `Dockerfile` in this folder is the official `postgres:18` image with the extension,
created in the image's database at its first start:

```sh
cd pgext
docker build --pull -t postgres-sqlforge:18 .
```

Use `postgres-sqlforge:18` wherever you used `postgres:18` (`docker run`, your compose
file). A new container creates the extension in its database (`POSTGRES_DB`) by itself.
To move to a newer 18.x, build again: `--pull` takes the latest `postgres:18`.

A container whose data already exists (a volume from before) skips the image's start
scripts: create the extension in each database by hand:

```sh
docker exec -it <container> psql -U postgres -d <database> -c 'CREATE EXTENSION sqlforge_tree'
```

### Into a running container

Quick to try, but lost when the container is recreated. On the Debian-based image
(`postgres:18`, not `postgres:18-alpine`), from sqlforge's folder:

```sh
docker cp pgext <container>:/build
docker exec -u root <container> apt-get update
docker exec -u root <container> apt-get install -y --no-install-recommends gcc make postgresql-server-dev-18
docker exec -u root <container> make -C /build install
docker restart <container>
docker exec -it <container> psql -U postgres -d <database> -c 'CREATE EXTENSION sqlforge_tree'
```

The development files come with the latest PostgreSQL 18.x, which `apt-get install` puts in
place of the container's own (from 18.1 to 18.7, for example) while the old server keeps
running: `docker restart` starts the new one. The data stays as it is: a minor version
reads it unchanged.

## Without Docker

1. The build tools, and your PostgreSQL's development files (its headers and
   `pg_config`):
   - Debian, Ubuntu (PostgreSQL's apt repository):
     `sudo apt install gcc make postgresql-server-dev-18`
   - Fedora, RHEL (PostgreSQL's yum repository):
     `sudo dnf install gcc make postgresql18-devel`

   If this also upgrades your PostgreSQL 18 to a newer 18.x, restart it, as after any minor
   upgrade.
2. Build and install, with PostgreSQL 18's `pg_config` (it says where the server's files
   go; name it when several versions are installed):

   ```sh
   cd pgext
   make PG_CONFIG=/usr/lib/postgresql/18/bin/pg_config
   sudo make PG_CONFIG=/usr/lib/postgresql/18/bin/pg_config install
   ```

   On Fedora and RHEL, it is `/usr/pgsql-18/bin/pg_config`. Wherever it is,
   `pg_config --version` must say 18. If the build asks for `clang`, your PostgreSQL was
   built with JIT: install `clang` and `llvm`, or add `with_llvm=no` to both commands.
3. In each database sqlforge connects to, as a superuser:

   ```sh
   psql -U postgres -d <database> -c 'CREATE EXTENSION sqlforge_tree'
   ```

No restart is needed: PostgreSQL loads the library at the function's first call.

## Check

```sql
SELECT pg_catalog.sqlforge_tree('x');
```

`ERROR: prepared statement "x" does not exist` means the extension is there: the function
looks for the statement prepared under that name in your session. Without the extension,
sqlforge stops before reading any statement, and says how to install it.

## Remove

```sql
DROP EXTENSION sqlforge_tree;
```

## The files

- `sqlforge_tree.c`: the function.
- `sqlforge_tree--1.0.sql`: what `CREATE EXTENSION` runs; it declares the function.
- `sqlforge_tree.control`: the extension's description: its version, its library, its
  schema (`pg_catalog`, so it is found whatever the search path).
- `Makefile`: the build, with PostgreSQL's own rules for extensions (PGXS).
- `Dockerfile`: `postgres:18` with the extension. sqlforge's tests run on it, built as
  `sqlforge-postgres:18` (`tests/README.md`).
