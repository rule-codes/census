#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Shape {
        @Selection
        public struct Record: Equatable, Sendable {
            public let repository: String
            public let path: String
            public let kind: String
            public let shape: String
        }

        @Selection
        public struct Unread: Equatable, Sendable {
            public let repository: String
        }
    }

    extension Census.Shape {
        public static func statement(of run: Census.Run.ID) -> SQL.Expression<Record> {
            #sql(
                """
                SELECT DISTINCT r."repository" AS "repository", y."path" AS "path", y."kind" AS "kind", y."shape" AS "shape"
                FROM \(Census.Declaration.Record.self) y
                JOIN \(Census.Run.Member.self) m ON m."revision" = y."revision" AND m."run" = \(bind: run.underlying)
                JOIN \(Census.Revision.Record.self) r ON r."id" = y."revision"
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = y."revision" AND o."package" = y."package" AND NOT o."isFixture"
                JOIN \(Census.Target.Record.self) g
                    ON g."revision" = y."revision" AND g."package" = y."package" AND g."name" = y."target"
                WHERE y."shape" <> '' AND g."kind" = 'regular' AND NOT \(Census.Rule.suffix(#"g."name""#, " Test Support"))
                    AND EXISTS (
                        SELECT 1
                        FROM \(Census.Declaration.Record.self) z
                        JOIN \(Census.Run.Member.self) n ON n."revision" = z."revision" AND n."run" = \(bind: run.underlying)
                        WHERE z."shape" = y."shape" AND z."kind" = y."kind" AND z."revision" <> y."revision"
                            AND z."path" <> y."path"
                    )
                """,
                as: Record.self
            )
        }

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

#if SQL
    extension Census.Shape.Row {
        public init?(_ record: Census.Shape.Record) {
            guard let kind = Census.Declaration.Kind(rawValue: record.kind) else { return nil }
            self.init(
                kind: kind,
                text: record.shape,
                bearer: .init(repository: Census.Repository.ID(record.repository), path: Census.Declaration.Path(dotted: record.path))
            )
        }
    }
#endif
