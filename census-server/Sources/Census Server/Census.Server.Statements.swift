public import Cardinal
public import Census
public import SQL

extension Census.Server {
    public struct Statements: Swift.Sendable, Swift.Hashable {
        public var time: Swift.Duration
        public var rows: Cardinal

        public init(time: Swift.Duration = .seconds(1), rows: Cardinal = 10_000) {
            self.time = time
            self.rows = rows
        }
    }
}

extension Census.Server.Statements {
    public func line(_ observation: SQL.Observation) -> Swift.String? {
        let milliseconds = Self.milliseconds(observation.duration)
        let text = Self.text(observation.statement)
        if let failure = observation.failure {
            return "statement failed after \(milliseconds) ms: \(text): \(failure)"
        }
        guard observation.duration >= time || observation.rows >= rows else { return nil }
        return "statement took \(milliseconds) ms, \(observation.rows) rows: \(text)"
    }

    public func observer(
        _ say: @escaping @Sendable (Swift.String) -> Swift.Void
    ) -> @Sendable (SQL.Observation) -> Swift.Void {
        let statements = self
        return { observation in
            if let line = statements.line(observation) { say(line) }
        }
    }

    static func text(_ statement: Swift.String, limit: Swift.Int = 160) -> Swift.String {
        let words = statement.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard words.count > limit else { return words }
        return Swift.String(words.prefix(limit)) + "…"
    }

    static func milliseconds(_ duration: Swift.Duration) -> Swift.Int64 {
        let (seconds, attoseconds) = duration.components
        return seconds * 1000 + attoseconds / 1_000_000_000_000_000
    }
}
