extension Census.Result {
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
    public var description: String { rawValue }
}

extension Census.Result.Reason {
    public init?(state: Census.Check.State, detail: String) {
        func says(_ words: String...) -> Bool { words.contains { detail.contains($0) } }
        switch state {
        case .green, .excepted, .empty, .offplatform:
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
