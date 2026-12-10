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
        }
    }

    extension Census.Role.Other {
        @Selection
        public struct Record: Equatable, Sendable {
            public let holder: String
            public let repository: String
            public let path: String
            public let kind: String
        }
    }

    extension Census.Role {
        public static func statement(of run: Census.Run.ID) -> SQL.Expression<Record> {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run))
                SELECT p."repository" AS "holder", p."class" AS "class", r."description" AS "description"
                FROM "placed" p
                JOIN \(Census.Revision.Record.self) r ON r."id" = p."id"
                """,
                as: Record.self
            )
        }
    }

    extension Census.Role.Other {
        public static func statement(of run: Census.Run.ID) -> SQL.Expression<Record> {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run)), \(Census.Rule.downstream(in: run)),
                "declarers" AS MATERIALIZED (
                    SELECT p."id" AS "id", p."repository" AS "repository" FROM "placed" p
                    UNION ALL
                    SELECT d."id" AS "id", d."repository" AS "repository" FROM "downstream" d
                )
                SELECT DISTINCT h."repository" AS "holder", r."repository" AS "repository", y."path" AS "path", y."kind" AS "kind"
                FROM "placed" h
                JOIN \(Census.Declaration.Record.self) y
                    ON y."concept" = h."concept" AND y."enclosing" = '' AND y."revision" <> h."id"
                JOIN "declarers" r ON r."id" = y."revision"
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = y."revision" AND o."package" = y."package" AND NOT o."isFixture"
                JOIN \(Census.Target.Record.self) g
                    ON g."revision" = y."revision" AND g."package" = y."package" AND g."name" = y."target"
                WHERE h."concept" <> '' AND y."kind" <> \(bind: Census.Declaration.Kind.macro.rawValue)
                    AND g."kind" = 'regular' AND NOT \(Census.Rule.suffix(#"g."name""#, " Test Support"))
                """,
                as: Record.self
            )
        }
    }

    extension Census.Role {
        public init?(_ record: Record) {
            guard let stated = Census.Repository.Class(rawValue: record.class) else { return nil }
            self.init(holder: Census.Repository.ID(record.holder), class: stated, description: record.description)
        }
    }

    extension Census.Role.Other {
        public init?(_ record: Record) {
            guard let kind = Census.Declaration.Kind(rawValue: record.kind) else { return nil }
            self.init(repository: Census.Repository.ID(record.repository), path: Census.Declaration.Path(dotted: record.path), kind: kind)
        }
    }
#endif
