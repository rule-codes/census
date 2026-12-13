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
        public static func statement(of run: Census.Run.ID) -> some SQL::SQL.Statement<Record> {
            let classes = Census.Repository.Class.downstream.map { Swift.String?.some($0.description) }
            let revised = Census.Target.Record
                .join(Census.Revision.Record.all) { g, r in r.id.eq(g.revision) && r.class.in(classes) }
            let members = revised.join(Census.Run.Member.all) { _, r, m in m.revision.eq(r.id) && m.run.eq(run.underlying) }
            let packaged = members.join(Census.Package.Record.all) { g, _, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(g.revision) && o.package.eq(g.package)
                return same && !o.isFixture
            }
            let built = packaged.where { g, _, _, _ in
                let kind: some SQL::SQL.Query.Expression<Bool> = g.kind.in(["regular", "executable"])
                return kind && !Census.Target.Record.support(g)
            }
            return built.select { g, r, _, o in
                let stated: some SQL::SQL.Query.Expression<Swift.String> = r.class ?? ""
                return Record.Columns(
                    repository: r.repository,
                    class: stated,
                    isNested: o.isNested,
                    target: g.name,
                    files: g.files,
                    lines: g.lines
                )
            }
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
