#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Run {
        @Table("runDerived")
        public struct Derived: SQL::SQL.Table, Equatable, Sendable {
            public let run: Int

            public init(run: Census.Run.ID) {
                self.run = run.underlying
            }
        }
    }

    extension Census.Run.Derived {
        public static func of(_ run: Census.Run.ID) -> SQL::SQL.Where<Self> {
            Self.where { $0.run.eq(run.underlying) }
        }

        public static func removal(of run: Census.Run.ID) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.run.eq(run.underlying) }.delete()
        }

        public static func removal(before oldest: Census.Run.ID) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.run < oldest.underlying }.delete()
        }

        public static var latest: some SQL::SQL.Statement<Int?> {
            Self.select { $0.run.max() }
        }

        public static var removal: SQL::SQL.DeleteOf<Self> {
            Self.delete()
        }
    }
#endif
