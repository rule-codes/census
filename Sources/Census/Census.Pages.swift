public import Interface

extension Census {
    /// What a client may ask of the census: the work list, the findings, the runs, and the latest checks and lint
    /// counts of the sweeps. Each question is a public
    /// reading page, served as a page, as its JSON copy and as an MCP tool, all from this one declaration.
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
        }
    }
}
