extension Census.Result {
    /// Why a result is not green: its sources do not compile (`compile`), a test fails (`test`) or crashes (`crash`),
    /// its tests did not end in their time (`timeout`), a repository it depends on does not build (`dependency`), the
    /// sweep's tools failed (`tool`), its checkout could not be fetched (`fetch`), the sweep's time ran out before it
    /// (`time`), or the platform cannot build it (`unsupported`).
    public enum Reason: String, CaseIterable, Hashable, Sendable {
        case compile
        case test
        case crash
        case timeout
        case dependency
        case tool
        case fetch
        case time
        case unsupported
    }
}

extension Census.Result.Reason: CustomStringConvertible {
    /// The word as a record and an address spell it.
    public var description: String { rawValue }
}

extension Census.Result.Reason {
    /// The reason a sweep's words give for a result in `state`: none for a green or excepted result. A record that
    /// names no reason is read by its detail, as the sweep scripts write it.
    public init?(state: Census.Check.State, detail: String) {
        func says(_ words: String...) -> Bool { words.contains { detail.contains($0) } }
        switch state {
        case .green, .excepted:
            return nil

        case .notbuilt:
            self = .dependency

        case .red:
            self =
                if says("did not end within", "reached its time limit") {
                    .timeout
                } else if says("a test fails") {
                    says("Fatal error", "exited with signal", "crashed", "Precondition failed", "Assertion failed", "signal ")
                        ? .crash : .test
                } else {
                    .compile
                }

        case .notrun:
            self =
                if says("fetch") {
                    .fetch
                } else if says("no library target") {
                    .unsupported
                } else if says("time", "ended before", "ended without a result", "did not end", "not reached") {
                    .time
                } else {
                    .tool
                }
        }
    }
}
