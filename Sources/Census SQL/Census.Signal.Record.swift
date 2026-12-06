#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Signal {
        /// A signal's row, unique by repository, kind and signal; the signals of a kind are replaced each time a sweep of
        /// that kind is recorded. Its repository is lowercased, as GitHub compares names.
        @Table("signals")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let kind: String
            public let signal: String
            public let detail: String

            public init(_ found: Census.Signal.Found) {
                repository = found.repository.underlying.lowercased()
                kind = found.kind.rawValue
                signal = found.signal.rawValue
                detail = found.detail
            }
        }
    }

    extension Census.Signal.Found {
        /// The signal a row holds; none when the row names a kind or signal this build does not read.
        public init?(_ record: Census.Signal.Record) {
            guard
                let kind = Census.Check.Kind(rawValue: record.kind),
                let signal = Census.Signal(rawValue: record.signal)
            else { return nil }
            self.init(signal: signal, repository: .init(record.repository), kind: kind, detail: record.detail)
        }
    }
#endif
