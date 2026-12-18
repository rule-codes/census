#if SQL
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Check.Request.Record {
        public static var chronological: SQL::SQL.SelectOf<Self> { Self.order(by: \.at) }
    }

    extension Census.Check.Request {
        @Table("checkRequests")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let kind: String
            public let at: Time.Instant

            public init(_ request: Census.Check.Request) {
                repository = request.repository.underlying.lowercased()
                head = request.head.rawValue
                kind = request.kind.rawValue
                at = request.at
            }
        }
    }

    extension Census.Check.Request {
        public init?(_ record: Record) {
            guard let head = Git.Object.ID(rawValue: record.head), let kind = Census.Check.Kind(rawValue: record.kind) else { return nil }
            self.init(repository: .init(record.repository), head: head, kind: kind, at: record.at)
        }
    }
#endif
