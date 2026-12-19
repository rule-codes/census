# census

A product of rule-codes (`class: product`).

census is a database of facts about a fleet of Swift packages, and the fleet rules asked of it. A fact is what one
revision of one repository declares: its packages, their dependencies, products and targets, and the types its
targets declare. A fleet rule is a rule that one package cannot decide: it needs another package's facts, or the
classes of the repositories it takes. A rule that one file or one package decides stays in `rule codes lint`.

The root package is the census itself and names no database driver. The command is in the nested package
`census-server`, which does.

## Get findings

Build the command. It needs Swift 6.4, and `git`, `swift` and `gh` (signed in, `gh auth login`) on `PATH`.

    cd census-server
    swift build --product census
    alias census="$(swift build --show-bin-path)/census"    # in a shell that keeps no state, call that path in full

Name the database once. It is a SQLite file, created when missing, or a PostgreSQL URL without a password: the
password is read from `POSTGRES_PASSWORD` (or `DATABASE_PASSWORD`), and a URL that holds one is refused. Every
command also takes it as `--database`. The schema is installed or migrated by whichever command opens it first.

The lasting census is PostgreSQL on this Mac, as the macOS user and with no password. `postgres:///census` names it:
the server on this machine, reached over its Unix-domain socket as the user the process runs as, the way libpq reads
a URL with no host. Make it, migrate it, store a run and ask:

    createdb census                                                   # once; it fails when the database exists, which is fine
    export CENSUS_DATABASE=postgres:///census
    census runs                                                       # opens and migrates; lists the runs stored so far
    census ingest --cache ~/.cache/census --control rule-codes
    census worklist > worklist.jsonl                                  # the latest run's work list, to a file of your choice

An ingest of the whole fleet at its pushed heads takes about ten minutes, also when little changed: every repository
is fetched and read again. Its summary counts the packages it found and the packages it read; the difference is its
failures, stored in the table `failures`.

Elsewhere: `export CENSUS_DATABASE=$HOME/census.sqlite`, or `postgres://census@host:5432/census POSTGRES_PASSWORD=…`.

Read a fleet and store it as one run, from exactly one of three places:

    census ingest --cache ~/.cache/census --control invented --account someone        # a fleet over organizations and an account
    census ingest --cache ~/.cache/census --control rule-codes                 # the fleet in one organization
    census ingest --cache ~/.cache/census --roster roster.txt invented/alpha   # a roster at its pushed heads
    census ingest --root ~/fleet                                               # checkouts as they are
    census ingest --tables ~/runs/monday                                       # a run written earlier as JSON tables

Or read for a census elsewhere, without a database: `census read --cache <directory> --pushed pushed.json --held
held.json --out <directory>` reads the repositories whose pushed head (`{"owner/name": "<commit>"}`) the census does
not hold (what it answers: `{"reader": 3, "heads": {…}}`) and writes them as `reading-0001.json` and so on, at most
`--documents` repositories each (10), for that census to store. Each document names its reading (`"reading"`), so
the census stores the documents of one reading as one run.

- `--cache` reads what is pushed. With `--control`, the fleet is every repository of that organization and of each
  `--account`, listed on GitHub, archived ones left out: `--control rule-codes` reads the repositories of rule-codes.
  The token is `GH_TOKEN`, or else what `gh auth token` prints; census holds it in memory and never prints it. A
  personal account is listed by `gh repo list`: the GitHub client has no request for it yet (rule-codes/github#2). A roster adds to that, or is
  the fleet alone: the `owner/name` arguments and the lines of `--roster` (an empty line and a line starting with `#`
  name nothing). Each repository is cloned into `<cache>/<owner>/<name>` at depth 1, or
  fetched and fast-forwarded there, and then the cache is read. Nothing outside the cache is written, and a clone the
  roster no longer names is left out of the run. `--remote` replaces `https://github.com/`. A repository that cannot
  be fetched fails the command after the others were tried. `census fetch` does the fetching alone and prints one line per
  repository: `{"repository":…,"head":…,"change":"cloned"}`, or `forwarded`, or `unchanged`.
- `--root` reads a directory of checkouts, for a machine that holds clones already. Give the directory that holds
  `<owner>/<name>`, so that a repository's path is its name. `--exclude <prefix>` leaves a directory out.
- Whichever it is, a reading is stored only when every repository in it was clean. One with uncommitted changes
  fails the command, names the repositories and stores nothing.
- No checkout is written to: manifests are evaluated by `swift package dump-package` in `--scratch` (a directory
  under `TMPDIR` unless given), and sources are read by syntax alone. `--jobs` is how much runs at once (4).
  `--name` names the run; its instant is the clock's when the command starts.

`ingest` prints one line, `{"run":2,"stored":3,"known":661}`: the run's number, the revisions whose facts were
written, and those stored already, which only joined the run. Then ask:

    census findings                      # every rule, of the latest run
    census findings --rule "duplicate path" --run 1
    census worklist                      # the same findings as what there is to do, package by package
    census kinds                         # every kind package, its parent, where it stands, the round it folds in
    census runs                          # {"run":1,"name":"monday","at":1795800037}, oldest first
    census tally                         # rows per table, over every revision stored

`findings` prints one line per finding to standard output, rule by rule, in an order that is the same on every
engine:

    {"rule":"glue package","package":"invented/alpha","detail":"alpha"}

`package` is the package's path under what was read, and `detail` is what breaks the rule there (the table under
Rules). Standard error gets one line per rule, `census: duplicate path: 145 findings, 73 packages, 59 details`: a
package may break a rule several times, and one detail, such as a duplicated path, belongs to several packages. No
finding prints nothing and exits 0. A command that fails says why on standard error and exits 1; one that is spelled
wrong exits 64. `census <command> --help` lists every option.

`worklist` is a view over the findings, never a second answer: each line is a finding with the action of its rule,

    {"rule":"kind package","package":"invented/alpha-beta","action":"fold the package into its parent","detail":"invented/alpha"}

by package, then by rule, then by detail. Standard error gets a line per rule that found something, then
`census: kinds: 46 packages: 14 fold, 22 cycle, 10 class`, then `census: 659 items in 227 packages`. `--run` asks an
earlier run. An action is the rule's and the same for each of its findings (`Census.Rule.Action`); the detail says
to what.

Nothing a rule finds is stored, so an earlier run answers a rule written later. A run judges a package only when
its repository states the class of a library; without one every rule answers nothing for that package.

## Pages

What a client may ask is one contract, `Census.Pages`: the work list, the findings, the runs, and the latest checks and
lint counts of the sweeps. `Census Pages` answers it over the store, leaving out every package, check, lint count, edge and
count of each repository the inventory does not hold as public: one placed private or internal, and one census holds
that is not placed at all. `Census Site` serves each answer as a page under `/repositories` and as its JSON
copy (the same path with `.json`): `/repositories`, `/repositories/<owner>/<name>`,
`/repositories/findings?rule=package-cycle` and `/repositories/runs`, each with `?run=<number>` for an earlier run,
and `/repositories/checks?repository=<owner>/<name>&kind=macos&state=red` and
`/repositories/lint?repository=<owner>/<name>&tool=swift-linter`, each query optional. A check page answers, for each
repository and kind, the latest check, and then filters it: `state=red` is the repositories whose latest check is red.
Checks and lint counts are answered only for the repositories the latest run holds, so one retired, renamed or made
private leaves the pages (with no run stored there are none). The page of one repository also shows its latest checks
and lint counts. `Census MCP` serves the same answers as the
tools `census_worklist`, `census_findings`, `census_runs`, `census_checks` and `census_lint`. A JSON copy is
`{"items": [...]}` (with `"checks"` and `"lint"` for one repository), `{"findings": [...]}`, `{"runs": [...]}`,
`{"checks": [...]}` or `{"lint": [...]}`, each row as the command prints it. A server composes them with the store it
opens.

`/repositories/burden?repository=<owner>/<name>` (the tool `census_burden`) is what a library makes its users resolve
and not build, from the run's manifests as SwiftPM resolves them. Per dependency of the library: its targets that take
it, the products that reach those targets, and the traits behind which every one takes it (none: unconditional). Per
user, resolved as a root: the products it takes, the library's traits it has on, the library's dependencies it builds,
those it resolves and does not build (`unbuilt`), every package it resolves only because of those (`resolved`), and
those a trait it does not enable keeps away (`kept`). A dependency is resolved when a target takes a product of it with
no trait condition or under a trait that is on; a product taken by name alone from a package not known keeps every
dependency. Traits are unified over the graph, and a package asked for no trait has `default`. A root builds all its
own targets; a package below builds the targets of the products taken from it and what they take. Without a
repository, the page lists every library one of whose users resolves a package for nothing or is kept from one.

## Placement

census's inventory, the table `placements`, is the one place a repository's data is kept: which organization or
account holds it, whether it is public or archived, and what is stated of it (`Census.Repository.Statement`): its
class, the organization it belongs in (`organization`: rule-codes, rule-forks, rule-interfaces or rule-products; its
owner is where it is held now), the family of its README, the platforms it builds for, its Embedded target, a fork's
upstream and the version it matches, and how its CI runs. No repository holds a file that states these.

Of a fork it also holds what its latest test run and its README say: how many tests of its upstream ran and how many
passed (`upstream-tests`, `upstream-passing`, `Census.Repository.Statement.Proof`), and the accepted differences
(`differences`), one text each. `census fork --repository <owner>/<name> --tests <count> --passing <count> --readme
README.md` states them and keeps what else is stated: the counts are the test run's, given by who ran it, and the
differences are the items of the list under the README's heading "What differs …" or "Accepted differences"
(`Census.Repository.Statement.differences(readme:)`). A README without that heading states none. Like `census
latest` it stores the fork in the database, or with `--out` writes a listing for `census post --kind placement`. A
placement's JSON row names each of these only where it is held.

`census place` lists where every repository of some owners is held: those `--owners` names, else those the inventory
holds, as `--inventory` (rule.codes' public placement) serves them. It asks GitHub's GraphQL API for each repository's
visibility and whether it is archived; it clones and reads no repository, and states nothing of any. An account's
private repositories are listed only for the account signed in; `--public` lists the public ones alone. It stores the
listing in the database, or with `--out` writes it to a file for `census post --kind placement`, which sends it to
`<census>/placement`. A listing keeps what the inventory states of a repository, but where its row states something;
only a complete listing (not `--public`) removes a repository of its owners that it does not list, and one it lists
under another of its owners keeps what was stated of it (`Census.Store.place(_:)`). What is stated of a repository is
written by `Census.Store.state(_:placing:at:)`, which a server mounts as the tool `census_state`
(`Census.MCP.state(_:)`) for those who may write it.

    census place --out placement.json                          # then: census post --kind placement placement.json
    census place --public --owners rule-codes --out placement.json

`Census.Pages(_:showing:)` answers every page and tool for the repositories of the visibilities it is told to show, public alone unless
the composition names more: `/repositories/placement` (`?owner=<login>`), its JSON copy `{"placement": [...]}`, the
tool `census_placement`, and the page of one repository, which shows its placement and answers for a public
repository that no run holds. A repository not shown is not found, exactly as one that is not placed. A server that
answers the people allowed to see every repository builds a second `Census.Pages` that shows them, and mounts its
`Census.MCP.server(_:version:)` where only they are answered; that one also answers repositories no placement holds.

A sweep is one workflow run that builds and tests every repository of the fleet on one kind of build (`linux`,
`macos`, `windows`, `embedded`, `linux-release`, `linux-default`), and on some Linux sweeps counts each repository's
lint findings. `Census.Refresh.swept(_:)` takes its record (`Census.Sweep(parsing:organization:)` reads it, naming
each repository under the control organization) and `Census.Store.record(_:)` keeps a check per repository, head
and kind (green, red, excepted, empty, offplatform, notbuilt or notrun), and a measured lint count per repository, head
and tool, the repository lowercased. `empty` says the check had nothing to judge, and `offplatform` that the package is
not for the check's platform: both pass, and neither is an exception. A row is replaced by a sweep that finished at the
same time or later, and kept against an earlier one; a `notbuilt` or `notrun` check, which says nothing of the head,
never replaces a verdict, and is always replaced by one. So records may arrive in any order and one sent twice changes
nothing. A check's `since` is when its present state began.

An exception is held only with an open issue that ends it. `census_state` states a repository's exceptions, each a kind
of check, an issue (`owner/name#number`) and who states it, with the time it was stated (`Census.Exception`). The server
reads the state of each exception's issue from GitHub on its timer and keeps it. An `excepted` check passes readiness
and candidacy only while an exception of that repository and kind has an issue GitHub last read as open; otherwise it
is missing as an exception without an open issue. `census_status` counts those apart, and it and `census_ready` list
each exception with its issue. A record that names a private repository is stored like any other; the public pages leave it
out.

`Census Refresh` keeps a server's census fresh, and reads no repository itself: reading needs git, a Swift
toolchain and far more processor than serving does, so a reader on another machine does it. The server answers what
it holds (`Census.Refresh.held()`: its reader's version and the head of each repository in its latest run), and
stores the documents a reader sends (`received(_:)`) as a run that carries every other repository of the latest run
over (`Census.Store.ingest(_:carrying:)`), so nothing is read twice. The documents of one reading are one run: a
document that names the reading of the latest run joins it (`Census.Store.ingest(_:joining:)`), and a document sent
again changes nothing. The server stores one document at a time. A document not stored within 25 seconds
(`deadline:`) of its arrival is answered with a failure, and its store is cancelled: it ends after the statement that
runs, rolled back, before the next document is stored. So a reader that sends it again does not add to a slow store.
The database copies the carried members and counts what each run holds; only a few rows a document come back. After a push its organization webhook names
(`Census.Refresh.Hook`, signed with HMAC-SHA-256), and on a timer after it listed the organization's
repositories, public and private, it only starts the reader: a workflow of the organization's `.github` repository. The reader is
`census read`: it compares the fleet's pushed heads with what the server holds, reads what differs, and writes
documents (`Census.Inventory.Document`, the JSON tables in one object with the reader's version) of a few
repositories each. So a missed push, a reader that failed and a server that holds nothing yet are mended by the next
start, and once every document is stored nothing differs. A document of another reader's version, of a repository
outside the organization, or read with uncommitted changes is refused whole.
After each run it keeps the latest runs, at most 100 (`keeping:`) and no more than together hold 2,000 revisions
(`holding:`), and removes the rest with every revision no kept run holds (`Census.Store.prune(keeping:holding:)`).
The latest run is always kept. So the server's database holds the facts of at most 2,000 revisions and the members
of at most 100 runs. A command on the Mac keeps every run.

What a sweep leaves is kept small by statements the database runs whole. After a sweep is recorded,
`Census.Query.Retaining` reads when the latest sweep of each kind started, and then removes, with one statement per
table, the results that a newer kept sweep supersedes (ranked by `row_number`, kept with `NOT EXISTS`), and the jobs
and lint totals of the sweeps it does not keep. `Census.Query.Summarizing` writes a kind's day as one
`INSERT … SELECT` over a common table expression, with the lower median by `row_number`. `Census.Query.Signalling`
still reads a kind's results into Swift and writes the signals it finds there: it becomes one `INSERT … SELECT` once
sql's typed API has a text cast, timestamp arithmetic and an ordered string aggregate. The reads a page asks, such as
the newest sweeps, the heads of the newest run and the newest run itself, are narrow statements of the columns used.

## Laws

- **Facts are stored once per revision.** A revision is a repository at a commit. Ingesting a commit that is stored
  writes nothing and only adds the revision to the new run. A dirty revision (uncommitted changes when read) is not
  its commit's: the store keeps it anew each time, and the command refuses it.
- **A run is the revisions read together**, one per repository. Every rule is asked of one run, the latest unless
  another is named, so an earlier run keeps its answer.
- **Nothing cross-package is stored.** A finding `(rule, package, detail)` is an answer computed per run, never a row
  of a table: a row of the rule's one statement, or, for `package cycle`, `kind package` and `lower namespace`, what `Census.Graph`, a
  pure function, makes of the rows of its statements. A new rule over the facts stored needs no migration and
  answers over every run already stored.
  One rule is judged when a reading arrives: `general body` reads members and resolved references, which are too
  large to store, so the store keeps only the bodies it finds, per revision, and its statement reads them per run.
- **Only what a rule reads is stored.** A reading holds every fact of its sources, and the JSON tables keep them
  whole; the store keeps what the rules ask of. A rule that needs a fact the store does not keep comes with a
  migration that adds it and a bump of the reader version, so the next run reads every repository again.
- **A repository's class is the inventory's.** A library is an `atom`, a `standard`, a `composition`, `extensions` or
  `pre-institute` (on its way to rule.codes); every other repository is `control`, `fork`, `product`, `instance`,
  `host`, `house`, `film`, `statute`, `statute-composition` or `none`. A stored revision takes the class the inventory
  states of its repository when it is stored, and again whenever the inventory changes, so an earlier run is asked
  with today's class. The reader reads no class.
- **The rules judge libraries.** A repository of a library class is judged (`general body` judges products, instances
  and hosts instead). A repository of any other class, and one
  the inventory states no class of, is stored and not judged, and a dependency on it is
  no finding (but for `private dependency`, which asks the placement).
- **A package's depth is derived per run, never stored.** It is 0 when the package takes no library of the run, and
  otherwise one more than the deepest library it takes, over every edge, gated or not. Packages on a cycle share one
  depth. No edge is judged for its direction.
- **A nested package is judged for what it takes, not for what it is called.** `private dependency` asks every
  package of a repository, nested or not. Every other rule asks root packages alone.
- **A test fixture is never judged.** A package under a directory named `Tests` in its repository is stored, and no
  rule asks it.
- **One model.** The core's values are the only statement of a fact. The reader produces them, the store's records and
  the JSON tables are written from them, and text is made of them only there, once at each edge.
- **The tables are read strictly.** A row that lacks a column, holds another kind of value there, or names a package or
  repository the run does not hold is an error that names the table, the row and the column.
- **The reader refuses what is no revision.** A repository without a commit, and a package that lies in no repository,
  is an error that names it: exclude its path to read the rest.
- **One write.** An ingest is one transaction: a failure leaves no run and no fact.
- **A read is one snapshot.** On PostgreSQL each read of the store is a transaction at `REPEATABLE READ`
  (rule-codes/postgresql begins every read so): it answers what was committed when it began, a write that commits
  while it runs stays out of it, and a read inside a write sees that write. The leaf's laws ask this of PostgreSQL;
  SQLite, with one connection, gives it by itself.
- **Time and identifiers are inputs.** A run's name and instant are given by the command, which reads the clock; the
  root reads none. A run's number and each revision's number are the next integer in the store.
- **One answer on every engine.** The store's laws (`Census.Laws.violations(of:)`) and each rule's
  (`Census.Laws.Case.all`) are functions of any ISO 9075 database: the root runs them on SQLite in memory, the leaf on
  a SQLite file and on PostgreSQL. A rule's statement orders nothing, because a text `ORDER BY` follows the
  collation a database was made with; `Census.Rule.ordered(_:)` orders the findings by their bytes.

## Rules

| `Census.Rule` | Finds | Detail |
| --- | --- | --- |
| `package cycle` | a library's root package on a cycle of edges, gated or not | the next package on the cycle: of the libraries it takes on the cycle, the first by its path's bytes |
| `duplicate path` | a key, a nested path with the requirements of the extension that declares it, that the root packages of two or more libraries declare (a typealias counts, a macro does not): on each that does not claim it, and on each that does when two or more claim it | the path, with ` where <requirements>` when it has some |
| `kind package` | a kind that folds | the parent |
| `lower namespace` | a public type (no typealias, no macro) a library's root package declares inside a type that a library below it declares, where the package declares no type at that enclosing path, its name does not claim the type's path, the type's last name is not the package's concept (a capability, `Binary.Formatter` in `formatter`), the package is not named under that library (a kind or a publication, `iso-80000-1` under `iso`), and no other library it takes reaches that library: the lower library could hold the type without a cycle. The census holds no type references, so every library the package takes counts as one the type may need | the path, then `belongs in` and the repository that declares the enclosing type |
| `general body` | a body that holds logic (a function, initializer, subscript, computed property or closure-valued member, not empty, not sugar in the meaning of the lint rule `method sugar`, not only assignments of names and literals) in a product, instance or host, its nested packages included, outside test targets, whose resolved references name no type a package of its repository declares. It is judged when the reading that holds the revision arrives | the target and the declaration, then the highest package it names: the one that reaches the most of the others through the types each names |
| `glue package` | a library whose root package declares a public member and no public type, typealias or macro but enums without cases | the concept its name claims |
| `unread manifest` | a manifest of a library that did not evaluate, outside a test fixture | why |
| `class placement` | a composition that needs nothing beyond the atoms: its root package ships a target, takes no library but atoms, gated or not, takes no package outside the fleet, and imports no platform framework where its own model is declared | the class it can have, `atom` |
| `private dependency` | a package of a public repository, root or nested, not a test fixture, that declares a dependency on a repository that is not public, also when only its tests take it | the dependency's repository |
| `frozen layout change` | a `@frozen` struct or enum whose layout differs from the layout census held when it was frozen | the path, then the layout it was frozen with and the layout it has now |
| `unconditioned trait dependency` | a package and a trait of it where a dependency is taken only by targets the trait gates (its sources, or a target that ships in no product and is taken only under the trait), and some source or test target takes it without `condition: .when(traits:)` for the trait (I7). A report: it gates nothing yet | the trait, then each such dependency with the targets that take it without the condition |

- **An edge.** A package takes a library when a regular target of it, not `… Test Support`, takes a product of that
  library. It is gated when every such target dependency names a trait, ungated otherwise. What only tests take is no
  edge.
- **What a package declares** is the public types, typealiases and macros of a library's root package in the regular
  targets, not `… Test Support`, that a library product ships, directly or through target dependencies; a macro or
  plugin target ships nothing it depends on.
- **A name claims a path** when the path's leading components, read whole from the first, have the concept the
  repository's name claims: `swift-x-y` claims `X.Y` and `X.Y.Z`, not `X`; `swift-iso-9945` claims `ISO.9945`, and
  `swift-rfc-3986` does not claim `IETF.RFC.3986`. `swift-x-standard` claims `X.Standard`, not `X`. One leading
  `swift-` is no part of the concept, so a name without it claims what the name with it claims: `x-y` claims `X.Y`,
  and `buffer` claims `Buffer`. A standards package's name starts with its authority, so `ietf-rfc-3986` claims
  `IETF.RFC.3986`, `iso-32000` claims `ISO.32000` and `microsoft-windows-32` claims `Microsoft.Windows.32`.
- **A kind folds in rounds.** A kind is a library of any class but `standard`, no glue, whose root package declares
  its own concept under the concept of a library it takes, its parent. `Census.Graph` judges the kinds in passes, in
  the order of their paths' bytes, on the ungated edges with the kinds folded so far merged into their parents: a
  kind stands on `cycle` when another of its dependencies reaches its parent, else on `class` when its parent is an
  atom and another is no atom, else it folds in this pass's round. A kind that cannot fold, or is held in its parent, is no finding;
  glue never stands as a package, and one with no public member is not found here.
- **What a composition needs.** A package outside the fleet counts when a regular target, not `… Test Support`, takes
  a product of a dependency that names a repository the run does not place; what only a macro target takes, as
  swift-syntax, does not. A platform framework is a module in `Census.Import.frameworks`: the frameworks of Apple's
  SDKs but `Foundation`, with `MachO` and `os`, held in the source so that a run answers the same on a machine with no
  SDK. An import of one, unless the target takes a dependency of that module's name (the fleet's own `Kernel`), counts
  in the primary target, the shipped target with the concept its repository's name claims, and in every shipped target
  when the package has no primary target; in a target beside a primary target it is platform glue, which is a target
  of whatever class its package has.
- **What one package decides is `rule codes lint`'s.** Strata, a missing primary product, product names, untraited
  secondary dependencies and a top-level type's owner are asked by the lint, so census asks only what needs the
  fleet.
- **A rule states its cases itself.** There is no list of exceptions: a finding is fixed, or the rule is made exact.

### Frozen types

`@frozen` says a type is designed to stay as it is. census holds each public type's layout across runs, in the table
`layouts`: a struct's stored instance properties as `name: Type`, an enum's cases with their associated values, in the
order they are declared. An enum without cases is a namespace and has no layout. A clean head that keeps a layout
counts one head more; one that changes it starts again from that head, unless the type was and is `@frozen`: then
census keeps the layout it was frozen with, and `frozen layout change` holds until the layout is restored or
`@frozen` is removed. To change a frozen type on purpose, remove `@frozen`, push, and freeze it again once census has
read it unfrozen.

`Census.Settled` asks the other way round: each public struct or enum with cases of a library's shipped targets that
is not `@frozen` and kept its layout over `Census.Settled.heads` heads in a row (5). It is a question, never a finding:
freeze the type, or write a line comment that starts with `UNFROZEN:` before it, with the reason it stays open
(`// UNFROZEN: a registry that gains codes.`). census reads that comment and no longer lists the type. The page is
`/repositories/settled?repository=<owner>/<name>`, the tool `census_settled`.

A dependency is matched to a repository by the `owner/name` its URL ends in; a path or registry dependency, and a
dependency on a repository the run did not read, is no finding. So a manifest that still names a repository where it
was, after the repository moved, names a repository the run did not read: the edge is seen again when the manifest
names the new place. `private dependency` matches a dependency to a repository by the placement, as GitHub compares
names.

## Targets

| Target | Role | Holds |
| --- | --- | --- |
| `Census` | core | the values: `Repository`, `Placement` with its `Listing` and `Owners`, `Revision` with its `Metadata` and `Facts`, `Check`, `Lint`, `Sweep`, `Package`, `Product`, `Target`, `Declaration`, `Extension`, `Member`, `Import`, `Reference`, `Run`, `Run.Reading`, `Rule` and its `Action`, `Finding` and its `Count`, `Worklist`, `Kind` and its `Standing`, `Graph`, `Tally` |
| `Census SQL` | rows and statements | a `Record` per table, `Rule.statement(for:in:)`, the one query of each rule a statement answers, and `Graph.nodes(of:)`, `edges(of:)` and `candidates(of:)`. It runs nothing |
| `Census Schema` | the migrator | `Census_Schema.migrator(for:)`: one migration per version, as `#sql`, naming no row type |
| `Census Store` | the store | `Census.Store` over any ISO 9075 database: `install`, `ingest`, `runs`, `tally`, `record` (a sweep), `checks`, `lint` |
| `Census Rules` | use case | `Census.Rules` over any ISO 9075 reader: `findings(of:in:)`, `kinds(in:)` |
| `Census Reader` | adapter | `Census.Reader`: reads checkouts by syntax alone (git, `swift package dump-package`, swift-syntax) into a `Run.Reading`; `Census.Reader.Cache` and `Roster`: the clones of a roster at their pushed heads |
| `Census Inventory` | adapter | the sixteen JSON tables as an export and import format, a sweep's record (`Census.Sweep(parsing:organization:)`), and `JSON(_:)`, the line a command prints for a finding, an item of the work list, a kind, a run, an ingestion, a tally, a check and a lint count |
| `Census Test Support` | fixtures and laws | `Run.Reading.sound`, `.unsound` and what the rules find in it, each in every `Census.Laws.Form`; `Census.Laws` for any database |
| `Census Server`, in `census-server` | composition | `Census.Server.Database`, `Session`, `Source`, `Clock`, and the commands, `Census.Server.CLI` |
| `census-server`, in `census-server` | executable | `main`, the product `census` |

```swift
let session = try await Census.Server.Session(.sqlite(file))          // the leaf: opens and migrates
let reading = try await Census.Server.Source.checkouts(root: fleet, excluded: [])
    .reading(name: "monday", at: Census.Server.Clock.now(), scratch: scratch, fanout: .init(jobs: 4))
let ingestion = try await session.ingest(reading)
let findings = try await session.findings(of: [.duplicatePath], in: ingestion.run)
let worklist = Census.Worklist(try await session.findings(in: ingestion.run))
```

In the root the same is `Census.Store(database)`, `Census.Reader.reading` and `Census.Rules(database)`, over a
database the caller opened.

## What is stored

Schema version 27 adds `organization`, `tests`, `passing` and `differences` (the text of a JSON array)
to `placements`.
Schema version 23 adds `isFrozen`, `staysUnfrozen` and `layout` to `declarations`, and the table `layouts`: one row
per type of a repository, keyed by repository, package, path and requirements, with the layout census holds, whether
it was frozen, the last head read, how many heads in a row held the layout, and since when. It names no revision or
run, so pruning leaves it; a type a repository no longer declares loses its row at the next clean head.
Schema version 12 drops the layer: a revision keeps the class it states, one that stated only a layer gets the
class it maps to, `library` is no class, and `layer`, `destination` and the table `governed` are dropped.
Schema version 11 adds `placements`: one row per repository, unique by owner (lowercased) and name, with its
visibility, whether it is archived, and its class; it names no run, so pruning leaves it.
Schema version 3 adds `checks` and `lint`, what the sweeps found, unique by repository, head and kind (or tool), and
indexed on repository, kind (or tool) and `at` for the latest of each. They name no revision or run: pruning leaves
them, and they are never pruned. Version 2: `repositoryRevisions`, `runs`, `runMembers`, and per revision `packages`, `packageDependencies`,
`packageTraits`, `products`, `targets`, `targetDependencies`, `imports`, `declarations` (the tables' `types`, the
public ones alone), `failures`. A target holds how many public members it declares (its column `members`),
which the glue rule asks; the members themselves, member uses, extensions and written references are not stored
(version 1 stored them, and no rule, page or command read them). A
revision's row holds the class the inventory states of its repository (`class`) and the `reader` version that read it. Where a checkout was hosted, its
`origin` and `organization`, is no fact of its commit: a run's member row holds it, lowercased as GitHub compares
names, and the rules place a library through it. A list (parameters, defaults, generics, traits and the like) is the
text of a JSON array. A declaration holds the `requirements` of the extension that declares it.
Derived at ingest because a rule joins on them: `packageDependencies.repository`; `concept` on a revision, a
target and a declaration, `enclosing` on a declaration, the concept of the path around it, and `claimed`,
whether its repository's name claims its path; `exposed` on a target, whether a library product ships it; and
`isFixture` on a package and on a failure. A target, a product, a trait and a dependency are unique by revision,
package and name (identity).

`Census.Revision.Facts.version` is the reader version, 10 since a declaration states whether it is frozen. A clean revision is one repository at one head read by one
version, so bump it in the commit that changes a fact, how one is read, or a column derived at ingest: the next run
reads every repository again, and earlier runs keep the revisions they read.
Resolved and unresolved references are a run's, not a revision's, and are not stored; a reading carries them so the
tables can be written out whole.

The schema and the rules keep to what SQLite and PostgreSQL both do. One thing in the schema is in both engines and
not in ISO 9075: the unique index on a clean revision's repository, head and reader is partial (`WHERE NOT "dirty"`).
Text is compared byte for byte, never by `LIKE`, whose case rules differ between the two.
`Sources/Census Schema/Migrations.lock` holds each version's SHA-256: a test refuses a locked version that changed,
and one the lock does not name. The schema each engine makes is recorded in `__Snapshots__` (SQLite in
`Census Schema Tests`, PostgreSQL in the leaf's tests) and compared by a test, which writes what it found and fails
once when the schema changes: the new snapshot goes in that commit.

No read plan of this rule set's statements has been checked. Over 675 repositories and 809 packages read from clones,
a debug build stored the run in a new SQLite file in 13 minutes and answered `census worklist` in 1.1 s; that run
was not stored in PostgreSQL.

`Census.Inventory.Tables(directory:)` reads a run written by `Census.Reader.run`. A run written by
census before these columns lacks `where_clause` on types,
`parameter_names` and `parameter_defaults` on members and `member` on references: add them.
A dotted path is split at every dot but a type's last name; a member whose types do not count to its `parameters` is
refused.

## What the census takes from rule.codes, and what it stands in for

Nothing here is a second implementation of something a rule.codes package has. A fact's fields are rule.codes types
where one exists: `Package.Name`, `Product.Name`, `Target.Name` (package); `Target.Kind`, `Product.Kind` and a
dependency's `Identity` (package-manager); `Version.Tools`; `Text.Line.Number`; `Path`; `Cardinal`;
`Git.Object.ID`; `GitHub.Repository.Slug`, read from a remote by its own `init?(remote:)`, and `GitHub.Owner.Login`;
`Package.Concept`, the concept a package's, a product's, a target's and a type's name claim; `Time.Instant`. Metadata
is read by yaml. Git is git's `Git.Client`,
JSON json, files file-system, arguments command, the databases sqlite and postgresql
behind the ISO 9075 call-level interface, and the clock kernel's.

Two things are stand-ins, each marked where it is declared with what must change and where:

| Stand-in | Goes when |
| --- | --- |
| `Census.Access` | the access-level enum of rule-codes/lint (`Lint.Visibility`) is in a target without SwiftSyntax |
| `Census.Package.Dependency.Kind` | rule.codes' SwiftPM standard makes its dependency source kind public, with a local repository told from a remote one |

One reading of a remote is the census's own, in `Census Reader`: `GitHub.Repository.Slug.init?(mirror:)` reads a
`file://` URL or an absolute path by its last two segments, for a cache whose `--remote` names a directory of mirrors
laid out as GitHub lays out repositories. A remote on any other host than github.com names no repository.

What rule.codes lacks, and the census does without rather than build:

- git's `fetch` takes no depth, so a clone that is fetched grows by the commits pushed since; and nothing in
  `Git.Client` asks a remote which branch is its default, so a clone follows the branch it was made at.
- `Command.main` prints a command's failure on standard output. The commands say theirs on standard error and leave
  through `Command.Error.exit`.

## Tests

The root's tests run on SQLite in memory, a test-only dependency, in under a second after the build: `swift test`.
The reader and the cache each have a test from end to end, on repositories made by `git init` in a temporary
directory; they run `git` and `swift package dump-package` and reach no network. The laws of the rules are asked of
invented fleets in one organization. The leaf's tests, and how to run the
laws on PostgreSQL, are in `census-server/README.md`. Fixtures are invented: never copy a name from a real run into
this repository.

## Not here yet

- Contracts (`@Interface`), HTTP and MCP.
