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
        public static func statement(of run: Census.Run.ID) -> some SQL::SQL.Statement<Record> {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            let structure = Census.Declaration.Kind.struct.rawValue
            let enumeration = Census.Declaration.Kind.enum.rawValue
            let revised = Census.Declaration.Record
                .join(Census.Revision.Record.all) { y, r in r.id.eq(y.revision) && r.class.in(libraries) }
            let members = revised.join(Census.Run.Member.all) { _, r, m in m.revision.eq(r.id) && m.run.eq(run.underlying) }
            let packaged = members.join(Census.Package.Record.all) { y, _, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(y.revision) && o.package.eq(y.package)
                return same && !o.isNested
            }
            let targeted = packaged.join(Census.Target.Record.all) { y, _, _, _, g in
                let same: some SQL::SQL.Query.Expression<Bool> = g.revision.eq(y.revision) && g.package.eq(y.package)
                return same && g.name.eq(y.target)
            }
            let laid = targeted.join(Census.Declaration.Layout.all) { y, r, _, _, _, l in
                let same: some SQL::SQL.Query.Expression<Bool> = l.repository.eq(r.repository) && l.package.eq(y.package)
                let path: some SQL::SQL.Query.Expression<Bool> = l.path.eq(y.path) && l.requirements.eq(y.requirements)
                return same && path
            }
            let shipped = laid.where { y, _, _, _, g, _ in
                let open: some SQL::SQL.Query.Expression<Bool> = !y.isFrozen && !y.staysUnfrozen
                return Census.Target.Record.shipped(g) && open
            }
            let kinded = shipped.where { y, _, _, _, _, _ in
                let cases: some SQL::SQL.Query.Expression<Int> = y.cases ?? 0
                let enumerated: some SQL::SQL.Query.Expression<Bool> = y.kind.eq(enumeration) && cases.gt(0)
                return y.kind.eq(structure) || enumerated
            }
            let kept = kinded.where { y, _, _, _, _, l in
                let heads: some SQL::SQL.Query.Expression<Bool> = l.heads.gte(Census.Settled.heads)
                return l.layout.eq(y.layout) && heads
            }
            return kept.distinct().select { y, r, _, _, _, l in
                Record.Columns(repository: r.repository, path: y.path, kind: y.kind, layout: y.layout, heads: l.heads)
            }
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
