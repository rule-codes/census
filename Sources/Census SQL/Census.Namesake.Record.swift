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
        public static func statement(of run: Census.Run.ID) -> some SQL::SQL.Statement<Record> {
            let atom = Census.Repository.Class.atom.rawValue
            let declaring = ([.atom, .composition] + Census.Repository.Class.downstream).map { Swift.String?.some($0.description) }
            let kinds = [Census.Declaration.Kind.struct, .class, .actor].map(\.rawValue)
            let enumeration = Census.Declaration.Kind.enum.rawValue
            let product = Census.Requirement.Kind.product.rawValue
            let support = Self.support
            let revised = Census.Declaration.Record
                .join(Census.Revision.Record.all) { y, r in r.id.eq(y.revision) && r.class.in(declaring) }
            let members = revised.where { _, r in r.id.in(Census.Run.Member.revisions(in: run)) }
            let packaged = members.join(Census.Package.Record.all) { y, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(y.revision) && o.package.eq(y.package)
                return same && !o.isFixture
            }
            let targeted = packaged.join(Census.Target.Record.all) { y, _, _, g in
                let same: some SQL::SQL.Query.Expression<Bool> = g.revision.eq(y.revision) && g.package.eq(y.package)
                return same && g.name.eq(y.target)
            }
            let atoms = targeted.join(Census.Revision.Record.all.as(Atom.self)) { y, _, _, _, a in
                let named: some SQL::SQL.Query.Expression<Swift.String> = y.concept.substr(y.enclosing.length() + 1)
                let kept: some SQL::SQL.Query.Expression<Bool> = a.class.eq(atom) && a.concept.not(in: support)
                return kept && a.concept.eq(named) && a.id.neq(y.revision)
            }
            let held = atoms.join(Census.Run.Member.all.as(Membership.self)) { _, _, _, _, a, n in
                n.revision.eq(a.id) && n.run.eq(run.underlying)
            }
            let nested = held.where { y, _, _, g, _, _ in y.enclosing.neq("") && Census.Target.Record.regular(g) }
            let kinded = nested.where { y, _, _, _, _, _ in
                let cases: some SQL::SQL.Query.Expression<Int> = y.cases ?? 0
                let enumerated: some SQL::SQL.Query.Expression<Bool> = y.kind.eq(enumeration) && cases.gt(0)
                return y.kind.in(kinds) || enumerated
            }
            let untaken = kinded.where { y, _, _, _, _, n in
                let taking = Census.Dependency.Record
                    .join(Census.Requirement.Record.all) { d, e in
                        let same: some SQL::SQL.Query.Expression<Bool> = e.revision.eq(d.revision) && e.package.eq(d.package)
                        return same && e.provider.lower().eq(d.identity)
                    }
                    .join(Census.Target.Record.all) { _, e, t in
                        let same: some SQL::SQL.Query.Expression<Bool> = t.revision.eq(e.revision) && t.package.eq(e.package)
                        return same && t.name.eq(e.target)
                    }
                    .where { d, e, t in
                        let taken: some SQL::SQL.Query.Expression<Bool> = d.revision.eq(y.revision) && d.repository.eq(n.origin)
                        let kind: some SQL::SQL.Query.Expression<Bool> = e.kind.eq(product) && t.kind.eq("regular")
                        return taken && kind
                    }
                return !taking.exists()
            }
            let alikes = Census.Declaration.Record.all.as(Alike.self)
            return untaken.distinct().select { y, r, _, _, a, _ in
                let alike =
                    alikes
                    .where { z in
                        let same: some SQL::SQL.Query.Expression<Bool> = z.revision.eq(a.id) && z.kind.eq(y.kind)
                        return same && z.shape.eq(y.shape)
                    }
                let shares: some SQL::SQL.Query.Expression<Bool> = y.shape.neq("") && alike.exists()
                return Record.Columns(atom: a.repository, repository: r.repository, path: y.path, kind: y.kind, sharesShape: shares)
            }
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
