#if Store && Rules
    import Cardinal
    public import Census
    public import Git
    import Tagged
    public import Time

    extension Census.Sweep {
        /// An invented sweep of `kind` that finished `at` seconds after the Unix epoch: a check per repository and
        /// commit in `checks`, in its state, and a count per repository, commit and tool in `lint`. Its run's address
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
                checks: checks.map { repository, commit, state in
                    .init(repository: repository, commit: commit, kind: kind, state: state, detail: "invented \(state.rawValue)", run: run, at: at)
                },
                lint: lint.map { repository, commit, tool, findings in
                    .init(repository: repository, commit: commit, tool: tool, findings: findings, run: run, at: at)
                }
            )
        }
    }
#endif
