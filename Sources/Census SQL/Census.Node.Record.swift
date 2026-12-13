#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Node {
        @Selection
        public struct Record: Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let `class`: String
        }
    }

    extension Census.Node {
        public typealias Statement = SQL.Expression<Record>
    }

    extension Census.Node {
        public init?(_ record: Record) {
            guard let stated = Census.Repository.Class(rawValue: record.class) else { return nil }
            self.init(revision: .init(record.revision), package: .init(record.package), class: stated)
        }
    }
#endif
