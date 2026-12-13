#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Candidate {
        @Selection
        public struct Record: Equatable, Sendable {
            public let kind: Int
            public let parent: Int
        }
    }

    extension Census.Candidate {
        public typealias Statement = SQL.Expression<Record>
    }

    extension Census.Candidate {
        public init(_ record: Record) {
            self.init(kind: .init(record.kind), parent: .init(record.parent))
        }
    }
#endif
