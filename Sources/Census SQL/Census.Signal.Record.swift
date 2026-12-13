#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Signal {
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
        public init?(_ record: Census.Signal.Record) {
            guard
                let kind = Census.Check.Kind(rawValue: record.kind),
                let signal = Census.Signal(rawValue: record.signal)
            else { return nil }
            self.init(signal: signal, repository: .init(record.repository), kind: kind, detail: record.detail)
        }
    }

    extension Census.Signal.Record {
        public static func of(repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(kind: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.kind.eq(kind) }.delete()
        }
    }
#endif
