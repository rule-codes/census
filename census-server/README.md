# census-server

The leaf of census: the nested package that names the database drivers, and so holds the composition, the `census`
command and the tests that link a driver. Nothing depends on it. What census is, its laws and rules, and how to use
the command are in the root's README, one folder up; this one says what is the leaf's own.

It names its root as `.package(name: "census", path: "..")`, so one commit is one build, and takes
rule-codes/postgresql with its `PostgresNIO` trait, rule-codes/sqlite, rule-codes/github with `HTTPClient` and
rule-codes/http-client with `AsyncHTTPClient` (the network transport that lists the control organization's repositories), process,
arguments and console.

| Target | Holds |
| --- | --- |
| `Census Server` | the composition, as a library. `Census.Server.Database`: what `--database` names. `Census.Server.Session`: that database opened and migrated, with the root's store and rules over it. `Census.Server.Source`: where a reading comes from. `Census.Server.Clock`: the one clock. `Census.Server.CLI`: the commands |
| `census-server` | the executable, the product `census`: `main`, and nothing a test would want |

## Laws

- **The leaf only chooses.** No statement, rule or fact is written here. A session hands the database a command
  named to `Census.Store` and `Census.Rules`, which are generic over any ISO 9075 database.
- **A PostgreSQL password is never an argument.** `--database` takes `postgres://user@host:port/database`; a URL that
  holds a password is refused, and the password is `DATABASE_PASSWORD` or else `POSTGRES_PASSWORD`.
- **A SQLite file is one file.** It is opened on one connection, without a write-ahead log beside it.
- **What is ingested is committed.** A reading that holds a repository with uncommitted changes is refused whole.
- **Standard output is the answer.** One JSON object per line. Progress, the summary and a failure go to standard
  error. A failed command exits 1, and one that is spelled wrong exits 64.
- **The instant is read here, once.** `Census.Server.Clock.now()`, when a command starts, to the second.
- **A large statement is logged.** On PostgreSQL the session gives rule-codes/postgresql a statement observer
  (`Census.Server.Statements`). Each statement that takes 1 second or more, or answers 10,000 rows or more, is one
  line on standard error with its time, its rows and its first 160 characters. A statement that failed, or ran out of
  time, is logged with its failure whatever its size. `CENSUS_STATEMENT_MILLISECONDS` and `CENSUS_STATEMENT_ROWS`
  change the limits.

## Build and test

    swift build --product census
    swift test

`swift test` runs the store's laws (`Census.Laws.violations(of:)`) and each rule's (`Census.Laws.Case.all`) on a
SQLite file, the session, the commands and the lines of the statement log. It reports the PostgreSQL suites as
**skipped**: the laws (twice), the laws of what a sweep keeps, the laws of a read at `REPEATABLE READ`, the statement
log of a session, and the schema against `__Snapshots__/schema.postgresql.txt`. Without a server a green run says
nothing about PostgreSQL.

The workflow `PostgreSQL` (`.github/workflows/postgresql.yml` in the root) runs them on
every push to `main`. Its job `laws` runs `swift test` here in the `swift:6.4-noble` image against a `postgres`
service, once on PostgreSQL 16 and once on 18, with `POSTGRES_HOST` set, so no PostgreSQL suite is skipped. Its job
`tests` runs the root's `swift test --enable-all-traits`. Each job has 60 minutes. The images come from the ECR
mirror of Docker's official images, because Docker Hub refused the runners' pulls. Nothing is cached: each run
resolves the current heads of the dependencies and prints them before it builds. The checkout is mounted at
`/census`, not `/package`: SwiftPM names a path package after its folder, and `package` collides with
rule-codes/package.

To run the laws on PostgreSQL yourself, name a server with the variables swift-postgresql's own tests read. The role must be
allowed to create databases: each suite makes a database of its own and drops it afterwards.

    POSTGRES_HOST=localhost POSTGRES_PORT=5432 POSTGRES_USER=census POSTGRES_PASSWORD=census POSTGRES_DB=census_test \
        swift test

The PostgreSQL schema snapshot says `NOT NULL` on a column's line alone. PostgreSQL 18 also lists each `NOT NULL` as
a named constraint, and the test leaves those rows out, so the snapshot is the same on 16 and on 18. A server, on
Ubuntu 24.04 with its `postgresql-16` package or the `postgresql-18` package from the PostgreSQL apt repository, as
root:

    pg_ctlcluster 18 main start                                           # or: pg_ctlcluster 16 main start
    su postgres -c "psql -c \"CREATE ROLE census LOGIN CREATEDB PASSWORD 'census'\" -c \"CREATE DATABASE census_test OWNER census\""
    su postgres -c "psql -c \"CREATE DATABASE census OWNER census\""      # one to keep runs in

On a Mac with Homebrew's PostgreSQL 18 the suites run as the Mac's own role, which Homebrew makes a superuser:
create the database named by `POSTGRES_DB` in `psql postgres`, and give any `POSTGRES_PASSWORD`, which local
connections do not ask for. Homebrew's server is made with an
`en_US` collation where Ubuntu's is `C`: the rules' answers do not depend on it (a law, in the root's README).

Measured on PostgreSQL 16.15 and SQLite 3.53, in a debug build: both PostgreSQL law suites passed in 3 seconds. On a
loaded Mac with PostgreSQL 18.6 they passed in 10 to 70 seconds. A run
of 664 repositories read from tables is stored in 34 s on SQLite and in about 130 s on PostgreSQL, after about 70 s
of reading the 227 MB of tables; storing the same run again writes no fact and takes under a second.
