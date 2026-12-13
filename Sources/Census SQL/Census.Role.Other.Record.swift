#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Role.Other {
        @Selection
        public struct Record: Equatable, Sendable {
            public let holder: String
            public let repository: String
            public let path: String
            public let kind: String
        }
    }

    extension Census.Role.Other {
        public static func statement(of run: Census.Run.ID) -> some SQL::SQL.Statement<Record> {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            let declaring = (Census.Repository.Class.libraries + Census.Repository.Class.downstream)
                .map { Swift.String?.some($0.description) }
            let macro = Census.Declaration.Kind.macro.rawValue
            let holders = Census.Revision.Record.all.as(Census.Rule.Holder.self)
                .where { h in h.class.in(libraries) && h.concept.neq("") }
                .where { h in h.id.in(Census.Run.Member.revisions(in: run)) }
            let declared = holders.join(Census.Declaration.Record.all) { h, y in
                let named: some SQL::SQL.Query.Expression<Bool> = y.concept.eq(h.concept) && y.enclosing.eq("")
                return named && y.revision.neq(h.id)
            }
            let revised = declared.join(Census.Revision.Record.all) { _, y, r in r.id.eq(y.revision) && r.class.in(declaring) }
            let members = revised.where { _, _, r in r.id.in(Census.Run.Member.revisions(in: run)) }
            let packaged = members.join(Census.Package.Record.all) { _, y, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(y.revision) && o.package.eq(y.package)
                return same && !o.isFixture
            }
            let targeted = packaged.join(Census.Target.Record.all) { _, y, _, _, g in
                let same: some SQL::SQL.Query.Expression<Bool> = g.revision.eq(y.revision) && g.package.eq(y.package)
                return same && g.name.eq(y.target)
            }
            let kept = targeted.where { _, y, _, _, g in y.kind.neq(macro) && Census.Target.Record.regular(g) }
            return kept.distinct().select { h, y, r, _, _ in
                Record.Columns(holder: h.repository, repository: r.repository, path: y.path, kind: y.kind)
            }
        }
    }

    extension Census.Role.Other {
        public init?(_ record: Record) {
            guard let kind = Census.Declaration.Kind(rawValue: record.kind) else { return nil }
            self.init(repository: Census.Repository.ID(record.repository), path: Census.Declaration.Path(dotted: record.path), kind: kind)
        }
    }
#endif
