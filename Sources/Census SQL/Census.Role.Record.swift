#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Role {
        @Selection
        public struct Record: Equatable, Sendable {
            public let holder: String
            public let `class`: String
            public let description: String?
            public let stated: String?
        }
    }

    extension Census.Role {
        public static func statement(of run: Census.Run.ID) -> some SQL::SQL.Statement<Record> {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            let members = Census.Revision.Record
                .join(Census.Run.Member.all) { r, m in m.revision.eq(r.id) && m.run.eq(run.underlying) }
                .where { r, _ in r.class.in(libraries) }
            let placed = members.join(left: Census.Placement.Record.all) { _, m, s in
                let slug: some SQL::SQL.Query.Expression<Swift.String> = s.owner + "/" + s.name.lower()
                return m.origin.lower().eq(slug)
            }
            return placed.select { r, _, s in
                let stated: some SQL::SQL.Query.Expression<Swift.String> = r.class ?? ""
                return Record.Columns(holder: r.repository, class: stated, description: r.description, stated: s.role)
            }
        }
    }

    extension Census.Role {
        public init?(_ record: Record) {
            guard let stated = Census.Repository.Class(rawValue: record.class) else { return nil }
            self.init(holder: Census.Repository.ID(record.holder), class: stated, description: record.description, stated: record.stated)
        }
    }
#endif
