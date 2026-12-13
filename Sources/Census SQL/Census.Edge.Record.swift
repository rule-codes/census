#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Edge {
        @Selection
        public struct Record: Equatable, Sendable {
            public let source: Int
            public let target: Int
            public let ungated: Int
        }
    }

    extension Census.Edge {
        public typealias Statement = SQL.Expression<Record>
    }

    extension Census.Edge {
        public init(_ record: Record) {
            self.init(source: .init(record.source), target: .init(record.target), gated: record.ungated == 0)
        }
    }
#endif
