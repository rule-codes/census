#if SQL
    public import Census
    import Path
    public import SQL
    import SQL_Macros
    public import Tagged
    import Text

    extension Census.Lock {
        @Selection
        public struct Listed: Equatable, Sendable {
            public let repository: String
            public let owner: String
            public let name: String
            public let type: String
            public let isInTests: Bool
            public let reason: String
            public let file: String
            public let line: Int
        }
    }

    extension Census.Lock {
        public static func statement(of run: Census.Run.ID) -> some SQL::SQL.Statement<Listed> {
            let members =
                Record
                .join(Census.Run.Member.all) { l, m in m.revision.eq(l.revision) && m.run.eq(run.underlying) }
            let revised = members.join(Census.Revision.Record.all) { l, _, r in r.id.eq(l.revision) }
            let packaged = revised.join(Census.Package.Record.all) { l, _, _, o in o.revision.eq(l.revision) && o.package.eq(l.package) }
            let targeted = packaged.join(Census.Target.Record.all) { l, _, _, _, g in
                let same: some SQL::SQL.Query.Expression<Bool> = g.revision.eq(l.revision) && g.package.eq(l.package)
                return same && g.name.eq(l.target)
            }
            return targeted.select { l, _, r, o, g in
                let tests: some SQL::SQL.Query.Expression<Bool> = o.isFixture || g.kind.eq("test")
                return Listed.Columns(
                    repository: r.repository,
                    owner: l.owner,
                    name: l.name,
                    type: l.type,
                    isInTests: tests,
                    reason: l.reason,
                    file: l.file,
                    line: l.line
                )
            }
        }
    }

    extension Census.Lock.Entry {
        public init?(_ listed: Census.Lock.Listed) {
            guard let line = UInt(exactly: listed.line) else { return nil }
            let file: Path
            do throws(Path.Error) {
                file = try Path(validating: listed.file)
            } catch {
                return nil
            }
            self.init(
                repository: Census.Repository.ID(listed.repository),
                owner: Census.Declaration.Path(dotted: listed.owner),
                name: listed.name,
                type: listed.type,
                isInTests: listed.isInTests,
                reason: listed.reason,
                file: file,
                line: .init(line)
            )
        }
    }
#endif
