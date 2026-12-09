#if SQL
    import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Thinning {
        /// A downstream regular non-Test Support target row of a run.
        @Selection
        public struct TargetRecord: Equatable, Sendable {
            public let repository: String
            public let `class`: String
            public let isNested: Bool
            public let target: String
            public let files: Int
            public let lines: Int
        }

        /// A downstream regular non-Test Support import row of a run.
        @Selection
        public struct ImportRecord: Equatable, Sendable {
            public let repository: String
            public let target: String
            public let module: String
            public let files: Int
        }

        /// A shipped regular target module of a placed library in a run.
        @Selection
        public struct LibraryModuleRecord: Equatable, Sendable {
            public let package: String
            public let module: String
        }
    }

    extension Census.Thinning {
        /// Every regular non-Test Support target of every downstream repository in `run`.
        public static func targets(of run: Census.Run.ID) -> SQL.Expression<TargetRecord> {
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
                as: TargetRecord.self
            )
        }

        /// Every module imported by a regular non-Test Support target of a downstream repository in `run`.
        public static func imports(of run: Census.Run.ID) -> SQL.Expression<ImportRecord> {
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
                as: ImportRecord.self
            )
        }

        /// Every shipped module name of every placed library in `run`, paired with the library's root package.
        public static func libraryModules(of run: Census.Run.ID) -> SQL.Expression<LibraryModuleRecord> {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run))
                SELECT DISTINCT p."repository" AS "package", REPLACE(g."name", ' ', '_') AS "module"
                FROM \(Census.Target.Record.self) g
                JOIN "placed" p ON p."id" = g."revision"
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = g."revision" AND o."package" = g."package" AND NOT o."isNested" AND NOT o."isFixture"
                WHERE \(Census.Rule.shipped("g"))
                """,
                as: LibraryModuleRecord.self
            )
        }
    }

    extension Census.Thinning.TargetRow {
        public init?(_ record: Census.Thinning.TargetRecord) {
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

    extension Census.Thinning.ImportRow {
        public init(_ record: Census.Thinning.ImportRecord) {
            self.init(
                repository: Census.Repository.ID(record.repository),
                target: record.target,
                module: record.module,
                files: Cardinal(UInt(max(0, record.files)))
            )
        }
    }
#endif
