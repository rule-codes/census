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
    }

    extension Census.Shape {
        public static func statement(of run: Census.Run.ID) -> some SQL::SQL.Statement<Record> {
            let members = Census.Declaration.Record
                .join(Census.Run.Member.all) { y, m in m.revision.eq(y.revision) && m.run.eq(run.underlying) }
            let revised = members.join(Census.Revision.Record.all) { y, _, r in r.id.eq(y.revision) }
            let packaged = revised.join(Census.Package.Record.all) { y, _, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(y.revision) && o.package.eq(y.package)
                return same && !o.isFixture
            }
            let targeted = packaged.join(Census.Target.Record.all) { y, _, _, _, g in
                let same: some SQL::SQL.Query.Expression<Bool> = g.revision.eq(y.revision) && g.package.eq(y.package)
                return same && g.name.eq(y.target)
            }
            let shaped = targeted.where { y, _, _, _, g in y.shape.neq("") && Census.Target.Record.regular(g) }
            return shaped.distinct().select { y, _, r, _, _ in
                Record.Columns(repository: r.repository, path: y.path, kind: y.kind, shape: y.shape)
            }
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
