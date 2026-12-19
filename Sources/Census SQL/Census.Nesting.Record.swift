#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Nesting {
        @Selection
        public struct Record: Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let path: String
            public let holder: Int
        }
    }

    extension Census.Nesting {
        public typealias Statement = SQL.Expression<Record>
    }

    extension Census.Nesting {
        public init(_ record: Record) {
            self.init(
                revision: .init(record.revision),
                package: .init(record.package),
                path: .init(dotted: record.path),
                holder: .init(record.holder)
            )
        }
    }
#endif
