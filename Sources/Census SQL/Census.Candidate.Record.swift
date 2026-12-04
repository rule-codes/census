#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Candidate {
        /// A row of ``Census/Graph/candidates(of:)``. It names no table: a kind is derived per run.
        @Selection
        public struct Record: Equatable, Sendable {
            public let kind: Int
            public let parent: Int
        }
    }

    extension Census.Candidate {
        /// A statement whose rows are these.
        public typealias Statement = SQL.Expression<Record>
    }

    extension Census.Candidate {
        /// The candidate a row holds.
        public init(_ record: Record) {
            self.init(kind: .init(record.kind), parent: .init(record.parent))
        }
    }
#endif
