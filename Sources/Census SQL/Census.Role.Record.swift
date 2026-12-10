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
        public static func statement(of run: Census.Run.ID) -> SQL.Expression<Record> {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run))
                SELECT p."repository" AS "holder", p."class" AS "class", r."description" AS "description",
                    s."role" AS "stated"
                FROM "placed" p
                JOIN \(Census.Revision.Record.self) r ON r."id" = p."id"
                LEFT JOIN \(Census.Placement.Record.self) s ON s."owner" || '/' || LOWER(s."name") = LOWER(p."origin")
                """,
                as: Record.self
            )
        }
    }

    extension Census.Role {
        public init?(_ record: Record) {
            guard let stated = Census.Repository.Class(rawValue: record.class) else { return nil }
            self.init(holder: Census.Repository.ID(record.holder), class: stated, description: record.description, stated: record.stated)
        }
    }
#endif
