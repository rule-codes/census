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
        public static func unread(of run: Census.Run.ID) -> some SQL::SQL.Statement<Unread> {
            Census.Revision.Record
                .join(Census.Run.Member.all) { r, m in m.revision.eq(r.id) && m.run.eq(run.underlying) }
                .where { r, _ in r.reader.neq(Census.Revision.Facts.version.underlying) }
                .select { r, _ in Unread.Columns(repository: r.repository) }
        }
    }
#endif
