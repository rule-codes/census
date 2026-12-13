#if SQL
    import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Thinning.Target {
        @Selection
        public struct Record: Equatable, Sendable {
            public let repository: String
            public let `class`: String
            public let isNested: Bool
            public let target: String
            public let files: Int
            public let lines: Int
        }
    }

    extension Census.Thinning.Target {
        public static func statement(of run: Census.Run.ID) -> SQL.Expression<Record> {
            #sql(
                """
                WITH \(Census.Rule.downstream(in: run))
                SELECT d."repository" AS "repository", d."class" AS "class", o."isNested" AS "isNested",
                    g."name" AS "target", g."files" AS "files", g."lines" AS "lines"
                FROM \(Census.Target.Record.self) g
                JOIN "downstream" d ON d."id" = g."revision"
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = g."revision" AND o."package" = g."package" AND NOT o."isFixture"
                WHERE g."kind" IN ('regular', 'executable') AND NOT \(Census.Rule.suffix(#"g."name""#, " Test Support"))
                """,
                as: Record.self
            )
        }
    }

    extension Census.Thinning.Target {
        public init?(_ record: Census.Thinning.Target.Record) {
            guard let stated = Census.Repository.Class(rawValue: record.class) else { return nil }
            self.init(
                repository: Census.Repository.ID(record.repository),
                class: stated,
                isNested: record.isNested,
                target: record.target,
                files: Cardinal(UInt(max(0, record.files))),
                lines: Cardinal(UInt(max(0, record.lines)))
            )
        }
    }
#endif
