#if HTML
    public import Census
    import Census_API
    public import HTML

    extension Census.HTML {
        /// The page of one repository: its work list, then its latest checks and lint counts, so a repository whose
        /// latest check is red reads as red here.
        public struct Repository: Sendable {
            let worklist: Worklist
            let checks: Checks
            let lint: Lint

            public init(_ worklist: Census.Worklist, checks: [Census.Check], lint: [Census.Lint]) {
                self.worklist = Worklist(worklist)
                self.checks = Checks(checks)
                self.lint = Lint(lint)
            }
        }
    }

    extension Census.HTML.Repository: HTML.View {
        public var body: some HTML.View {
            worklist
            HTML.h2 { "Checks" }
            checks
            HTML.h2 { "Lint" }
            lint
        }
    }
#endif
