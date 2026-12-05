#if Store && Rules
    import Cardinal
    public import Census
    public import Git
    import Tagged
    public import Time

    extension Census.Sweep {
        /// An invented sweep of `kind` that finished `at` seconds after the Unix epoch: a check per repository and
        /// head in `checks`, in its state, and a count per repository, head and tool in `lint`. Its run's address
        /// names `at`.
        public static func invented(
            _ kind: Census.Check.Kind = .linux,
            at seconds: Int64,
            checks: [(Census.Repository.ID, Git.Object.ID, Census.Check.State)],
            lint: [(Census.Repository.ID, Git.Object.ID, Census.Lint.Tool, Cardinal)] = []
        ) -> Self {
            let at = Time.Instant(secondsSinceUnixEpoch: seconds)
            let run = "https://invented.example/runs/\(seconds)"
            return .init(
                kind: kind,
                run: run,
                at: at,
                results: checks.map { repository, head, state in
                    .init(repository: repository, head: head, kind: kind, state: state, detail: "invented \(state.description)", run: run, at: at)
                },
                lint: lint.map { repository, head, tool, findings in
                    .init(repository: repository, head: head, tool: tool, findings: findings, run: run, at: at)
                }
            )
        }
    }
#endif
