#if SQL
    import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Thinning.Import {
        @Selection
        public struct Record: Equatable, Sendable {
            public let repository: String
            public let target: String
            public let module: String
            public let files: Int
        }
    }

    extension Census.Thinning.Import {
        public static func statement(of run: Census.Run.ID) -> SQL.Expression<Record> {
            #sql(
                """
                WITH \(Census.Rule.downstream(in: run))
                SELECT d."repository" AS "repository", i."target" AS "target", i."module" AS "module",
                    SUM(i."files") AS "files"
                FROM \(Census.Import.Record.self) i
                JOIN "downstream" d ON d."id" = i."revision"
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = i."revision" AND o."package" = i."package" AND NOT o."isFixture"
                JOIN \(Census.Target.Record.self) g
                    ON g."revision" = i."revision" AND g."package" = i."package" AND g."name" = i."target"
                WHERE g."kind" IN ('regular', 'executable') AND NOT \(Census.Rule.suffix(#"g."name""#, " Test Support"))
                GROUP BY d."repository", i."target", i."module"
                """,
                as: Record.self
            )
        }
    }

    extension Census.Thinning.Import {
        public init(_ record: Census.Thinning.Import.Record) {
            self.init(
                repository: Census.Repository.ID(record.repository),
                target: record.target,
                module: record.module,
                files: Cardinal(UInt(max(0, record.files)))
            )
        }
    }
#endif
