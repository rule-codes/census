public import GitHub
public import Interface

extension Census {
    /// What a client may ask of the census: the work list, the findings, the runs, the latest checks and lint
    /// counts of the sweeps, the lint by rule, the sweeps themselves, the latest results of the harness, the allocation counts, whether each repository is ready for its tag, the trait sets of a repository's manifests, each repository's results and days, and where each repository is held. Each
    /// question is a public reading page, served as a page, as its JSON copy and as an MCP tool, all from this one
    /// declaration.
    @Interface(inputConformances: ["Swift.Equatable", "Swift.Sendable"])
    public struct Pages: Pages.Interface, Sendable {
        public protocol Interface {
            /// The work list of `run`, or of the latest run, of every repository or of `repository` alone.
            func worklist(
                run: Census.Run.ID?,
                repository: Census.Repository.ID?
            ) async throws(Census.Absence) -> Census.Worklist
            /// What `rule`, or every rule, finds in `run`, or in the latest run.
            func findings(run: Census.Run.ID?, rule: Census.Rule?) async throws(Census.Absence) -> [Census.Finding]
            /// The runs stored, oldest first.
            func runs() async throws(Census.Absence) -> [Census.Run]
            /// The latest check of each repository on each kind of build, of every repository or of `repository`
            /// alone, of every kind or of `kind`, and kept only when its state is `state`, when one is given: a
            /// repository whose latest check is green is not answered for `state` red.
            func checks(
                repository: Census.Repository.ID?,
                kind: Census.Check.Kind?,
                state: Census.Check.State?
            ) async throws(Census.Absence) -> [Census.Check]
            /// The latest lint count of each repository for each tool, of every repository or of `repository` alone,
            /// of every tool or of `tool`.
            func lint(repository: Census.Repository.ID?, tool: Census.Lint.Tool?) async throws(Census.Absence) -> [Census.Lint]
            /// The latest lint counts by rule: the fleet's totals of each tool, rule and severity, of every tool or of
            /// `tool`; with `repository` that repository's counts, and with `rule` the count of each repository that
            /// holds that rule.
            func rules(
                repository: Census.Repository.ID?,
                tool: Census.Lint.Tool?,
                rule: Swift.String?
            ) async throws(Census.Absence) -> Census.Lint.Rules
            /// The sweeps kept, newest first, of every kind or of `kind`, with the size of the census's database; with
            /// `sweep` that sweep alone, with its jobs and the fleet's lint totals after it.
            func sweeps(kind: Census.Check.Kind?, sweep: Census.Sweep.ID?) async throws(Census.Absence) -> Census.Sweeps
            /// The latest result of the harness in each repository for each tool, of every repository or of
            /// `repository` alone, of every tool or of `tool` (`fix`, `rename`, `retire`).
            func harness(repository: Census.Repository.ID?, tool: Swift.String?) async throws(Census.Absence) -> [Census.Harness.Result]
            /// What each manifest of `repository` asks of each dependency that `run`, or the latest run, holds, and
            /// what it has to: the traits it names, the traits that gate a product it takes, and the traits it names
            /// without need.
            func traits(run: Census.Run.ID?, repository: Census.Repository.ID) async throws(Census.Absence) -> [Census.Traits.Derived]
            /// The latest allocation count of each repository, of every repository or of `repository` alone: each public
            /// call counted, with its count, what it expects and whether it held, and each declaration not counted with
            /// its reason; and the latest hop count of each.
            func counts(repository: Census.Repository.ID?) async throws(Census.Absence) -> Census.Allocations
            /// Whether each repository, or `repository` alone, is ready for its tag at the head the census read last:
            /// its lint finds nothing there, every platform check is green or excepted, `validate` is green and
            /// `allocations` green or excepted; with what is missing.
            func ready(repository: Census.Repository.ID?) async throws(Census.Absence) -> [Census.Readiness]
            /// Every result of `repository` in the sweeps of the last 14 days, newest first, of every kind or of `kind`.
            func results(repository: Census.Repository.ID, kind: Census.Check.Kind?) async throws(Census.Absence) -> [Census.Result]
            /// The daily summaries of `repository` over the last 90 days, newest first, of every kind or of `kind`.
            func days(repository: Census.Repository.ID, kind: Census.Check.Kind?) async throws(Census.Absence) -> [Census.Result.Day]
            /// The catalogue of the latest run: its libraries, by class and then by name, each with its depth; with
            /// `stated` those of that class, and with `name` those whose name holds it. (`class` is a keyword the
            /// interface's macro cannot name a field.)
            func catalogue(stated: Census.Repository.Class?, name: Swift.String?) async throws(Census.Absence) -> Census.Catalogue
            /// The catalogue's entry of `repository`: its class, its depth, its products, what it takes and what takes it.
            func entry(repository: Census.Repository.ID) async throws(Census.Absence) -> Census.Catalogue.Entry
            /// How the catalogue's libraries stand at their latest checks, platform by platform.
            func status() async throws(Census.Absence) -> Census.Status
            /// Where each repository is held, by owner and then by name: its owner, whether it is public, whether it is
            /// archived, the class it states and its depth in the latest run; of every owner or of `owner`, of every
            /// repository or of `repository`.
            /// A repository that is not placed, or is not shown to the one who asks, is not found.
            func placement(owner: GitHub.Owner.Login?, repository: Census.Repository.ID?) async throws(Census.Absence) -> [Census.Placement]
            /// Top-layer thinning opportunities of `run`, or of the latest run: top-heavy downstream repositories
            /// (leaves, hosts, instances) and low-level modules imported repeatedly across downstream repositories.
            func thinning(run: Census.Run.ID?, repository: Census.Repository.ID?) async throws(Census.Absence) -> Census.Thinning
        }
    }
}
