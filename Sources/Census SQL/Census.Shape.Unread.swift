#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Shape {
        @Selection
        public struct Unread: Equatable, Sendable {
            public let repository: String
        }
    }

    extension Census.Shape {
        public static func unread(of run: Census.Run.ID) -> SQL.Expression<Unread> {
            #sql(
                """
                SELECT r."repository" AS "repository"
                FROM \(Census.Revision.Record.self) r
                JOIN \(Census.Run.Member.self) m ON m."revision" = r."id" AND m."run" = \(bind: run.underlying)
                WHERE r."reader" <> \(bind: Census.Revision.Facts.version.underlying)
                """,
                as: Unread.self
            )
        }
    }
#endif
