#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Node {
        /// A row of ``Census/Graph/nodes(of:)``. It names no table: which libraries a run places is derived per run.
        @Selection
        public struct Record: Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let `class`: String
        }
    }

    extension Census.Node {
        /// A statement whose rows are these.
        public typealias Statement = SQL.Expression<Record>
    }

    extension Census.Node {
        /// The node a row holds; none when the row names a class this build does not know.
        public init?(_ record: Record) {
            guard let stated = Census.Repository.Class(rawValue: record.class) else { return nil }
            self.init(revision: .init(record.revision), package: .init(record.package), class: stated)
        }
    }
#endif
