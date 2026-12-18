#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Run {
        @Table("runs")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let id: Int
            public let name: String
            public let at: Time.Instant

            public init(_ run: Census.Run) {
                id = run.id.underlying
                name = run.name
                at = run.at
            }
        }
    }

    extension Census.Run {
        public init(_ record: Record) {
            self.init(id: .init(record.id), name: record.name, at: record.at)
        }
    }

    extension Census.Run.Record {
        public static var latest: some SQL::SQL.Statement<Int?> {
            Self.select { $0.id.max() }
        }
    }

    extension Census.Run.Record {
        public static var ordered: SQL::SQL.SelectOf<Self> {
            Self.order(by: \.id)
        }

        public static var newest: some SQL::SQL.Statement<Int> {
            Self.order { $0.id.desc() }.select { $0.id }
        }

        public static func identified(_ id: Census.Run.ID) -> SQL::SQL.Where<Self> {
            Self.where { $0.id.eq(id.underlying) }
        }

        public static func removal(before oldest: Census.Run.ID) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.id < oldest.underlying }.delete()
        }
    }
#endif
