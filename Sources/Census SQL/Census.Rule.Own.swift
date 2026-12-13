#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Rule {
        @Table("own")
        public struct Own: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let path: String
            public let requirements: String
            public let kind: String
            public let cases: Int?
            public let claimed: Bool
            public let concept: String
            public let enclosing: String
        }
    }

    extension Census.Rule.Own {
        public static func statement(in run: Census.Run.ID) -> some SQL::SQL.Query.Partial<Self> {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            let revised = Census.Declaration.Record
                .join(Census.Revision.Record.all) { y, r in r.id.eq(y.revision) && r.class.in(libraries) }
            let members = revised.where { _, r in r.id.in(Census.Run.Member.revisions(in: run)) }
            let packaged = members.join(Census.Package.Record.all) { y, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(y.revision) && o.package.eq(y.package)
                return same && !o.isNested
            }
            let targeted = packaged.join(Census.Target.Record.all) { y, _, _, g in
                let same: some SQL::SQL.Query.Expression<Bool> = g.revision.eq(y.revision) && g.package.eq(y.package)
                return same && g.name.eq(y.target)
            }
            let shipped = targeted.where { _, _, _, g in Census.Target.Record.shipped(g) }
            return shipped.distinct().select { y, _, _, _ in
                Self.Columns(
                    revision: y.revision,
                    package: y.package,
                    path: y.path,
                    requirements: y.requirements,
                    kind: y.kind,
                    cases: y.cases,
                    claimed: y.claimed,
                    concept: y.concept,
                    enclosing: y.enclosing
                )
            }
        }
    }
#endif
