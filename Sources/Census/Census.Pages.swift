public import Interface_Macro

extension Census {
    /// What a client may ask of the census: the work list, the findings and the runs. Each question is a public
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
        }
    }
}
