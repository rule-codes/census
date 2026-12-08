#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Edge {
        /// A row of ``Census/Graph/edges(of:)``. It names no table: an edge is derived per run.
        @Selection
        public struct Record: Equatable, Sendable {
            public let source: Int
            public let target: Int
            /// 1 when one target dependency that makes the edge names no trait condition, and 0 when every one does.
            public let ungated: Int
        }
    }

    extension Census.Edge {
        /// A statement whose rows are these.
        public typealias Statement = SQL.Expression<Record>
    }

    extension Census.Edge {
        /// The edge a row holds.
        public init(_ record: Record) {
            self.init(source: .init(record.source), target: .init(record.target), gated: record.ungated == 0)
        }
    }
#endif
