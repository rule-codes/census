#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Namesake {
        @Selection
        public struct Record: Equatable, Sendable {
            public let atom: String
            public let repository: String
            public let path: String
            public let kind: String
            public let sharesShape: Bool
        }
    }

    extension Census.Namesake {
        public static func statement(of run: Census.Run.ID) -> SQL.Expression<Record> {
            let support = Self.support
                .map { name -> ISO.`9075`.Fragment in "\(bind: name)" }
                .joined(separator: ", ")
            return #sql(
                """
                WITH \(Census.Rule.placed(in: run)), \(Census.Rule.downstream(in: run)),
                "atoms" AS MATERIALIZED (
                    SELECT p."id" AS "id", p."origin" AS "origin", p."repository" AS "repository", p."concept" AS "concept"
                    FROM "placed" p
                    WHERE p."class" = \(bind: Census.Repository.Class.atom.rawValue) AND p."concept" NOT IN (\(support))
                ),
                "declarers" AS MATERIALIZED (
                    SELECT p."id" AS "id", p."repository" AS "repository"
                    FROM "placed" p
                    WHERE p."class" IN (\(bind: Census.Repository.Class.atom.rawValue), \(bind: Census.Repository.Class.composition.rawValue))
                    UNION ALL
                    SELECT d."id" AS "id", d."repository" AS "repository" FROM "downstream" d
                )
                SELECT DISTINCT a."repository" AS "atom", r."repository" AS "repository", y."path" AS "path", y."kind" AS "kind",
                    (y."shape" <> '' AND EXISTS (
                        SELECT 1 FROM \(Census.Declaration.Record.self) z
                        WHERE z."revision" = a."id" AND z."kind" = y."kind" AND z."shape" = y."shape"
                    )) AS "sharesShape"
                FROM \(Census.Declaration.Record.self) y
                JOIN "declarers" r ON r."id" = y."revision"
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = y."revision" AND o."package" = y."package" AND NOT o."isFixture"
                JOIN \(Census.Target.Record.self) g
                    ON g."revision" = y."revision" AND g."package" = y."package" AND g."name" = y."target"
                JOIN "atoms" a ON a."concept" = SUBSTR(y."concept", LENGTH(y."enclosing") + 1) AND a."id" <> y."revision"
                WHERE y."enclosing" <> '' AND g."kind" = 'regular' AND NOT \(Census.Rule.suffix(#"g."name""#, " Test Support"))
                    AND (
                        y."kind" IN (
                            \(bind: Census.Declaration.Kind.struct.rawValue), \(bind: Census.Declaration.Kind.class.rawValue),
                            \(bind: Census.Declaration.Kind.actor.rawValue)
                        )
                        OR (y."kind" = \(bind: Census.Declaration.Kind.enum.rawValue) AND y."cases" > 0)
                    )
                    AND NOT EXISTS (
                        SELECT 1
                        FROM \(Census.Dependency.Record.self) d
                        JOIN \(Census.Requirement.Record.self) e
                            ON e."revision" = d."revision" AND e."package" = d."package" AND d."identity" = LOWER(e."provider")
                        JOIN \(Census.Target.Record.self) t
                            ON t."revision" = e."revision" AND t."package" = e."package" AND t."name" = e."target"
                        WHERE d."revision" = y."revision" AND d."repository" = a."origin"
                            AND e."kind" = \(bind: Census.Requirement.Kind.product.rawValue) AND t."kind" = 'regular'
                    )
                """,
                as: Record.self
            )
        }
    }

    extension Census.Namesake {
        public init?(_ record: Record) {
            guard let kind = Census.Declaration.Kind(rawValue: record.kind) else { return nil }
            self.init(
                atom: Census.Repository.ID(record.atom),
                repository: Census.Repository.ID(record.repository),
                path: Census.Declaration.Path(dotted: record.path),
                kind: kind,
                sharesShape: record.sharesShape
            )
        }
    }
#endif
