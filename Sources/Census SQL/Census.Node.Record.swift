#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Node {
        /// A row of ``Census/Graph/nodes(of:)``. It names no table: a library's layer is derived per run.
        @Selection
        public struct Record: Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let layer: String
        }
    }

    extension Census.Node {
        /// A statement whose rows are these.
        public typealias Statement = SQL.Expression<Record>
    }

    extension Census.Node {
        /// The node a row holds; none when the row names a layer this build does not know.
        public init?(_ record: Record) {
            guard let layer = Census.Layer(rawValue: record.layer) else { return nil }
            self.init(revision: .init(record.revision), package: .init(record.package), layer: layer)
        }
    }
#endif
