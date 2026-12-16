#if HTML
    public import Census
    import Census_Routing
    public import HTML

    extension Census.HTML {
        public struct Repository: Sendable {
            let worklist: Worklist
            let checks: Checks
            let lint: Lint
            let placement: Placement?

            public init(_ worklist: Census.Worklist, checks: [Census.Check], lint: [Census.Lint], placement: Census.Placement? = nil) {
                self.placement = placement.map { Placement([$0]) }
                self.worklist = Worklist(worklist)
                self.checks = Checks(checks)
                self.lint = Lint(lint)
            }
        }
    }

    extension Census.HTML.Repository: HTML.View {
        public var body: some HTML.View {
            if let placement {
                HTML.h2 { "Placement" }
                placement
                HTML.h2 { "Work list" }
            }
            worklist
            HTML.h2 { "Checks" }
            checks
            HTML.h2 { "Lint" }
            lint
        }
    }
#endif
