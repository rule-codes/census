#if SQL
    import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Settled {
        // UNFROZEN: A row of a query whose columns are still being designed.
        @Selection
        public struct Record: Equatable, Sendable {
            public let repository: String
            public let path: String
            public let kind: String
            public let layout: String
            public let heads: Int
        }
    }

    extension Census.Settled {
        public static func statement(of run: Census.Run.ID) -> SQL.Expression<Record> {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run))
                SELECT DISTINCT r."repository" AS "repository", y."path" AS "path", y."kind" AS "kind", y."layout" AS "layout",
                    l."heads" AS "heads"
                FROM \(Census.Declaration.Record.self) y
                JOIN "placed" r ON r."id" = y."revision"
                \(Census.Rule.rooted("y"))
                JOIN \(Census.Target.Record.self) g
                    ON g."revision" = y."revision" AND g."package" = y."package" AND g."name" = y."target"
                JOIN \(Census.Declaration.Layout.self) l
                    ON l."repository" = r."repository" AND l."package" = y."package" AND l."path" = y."path"
                    AND l."requirements" = y."requirements"
                WHERE \(Census.Rule.shipped("g")) AND NOT y."isFrozen" AND NOT y."staysUnfrozen"
                    AND (y."kind" = \(bind: Census.Declaration.Kind.struct.rawValue)
                        OR (y."kind" = \(bind: Census.Declaration.Kind.enum.rawValue) AND y."cases" > 0))
                    AND l."layout" = y."layout" AND l."heads" >= \(bind: Census.Settled.heads)
                """,
                as: Record.self
            )
        }
    }

    extension Census.Settled {
        public init?(_ record: Record) {
            guard let kind = Census.Declaration.Kind(rawValue: record.kind) else { return nil }
            self.init(
                repository: Census.Repository.ID(record.repository),
                path: Census.Declaration.Path(dotted: record.path),
                kind: kind,
                layout: record.layout,
                heads: Cardinal(UInt(max(0, record.heads)))
            )
        }
    }
#endif
