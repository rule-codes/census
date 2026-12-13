#if SQL
    public import Cardinal
    public import Census
    import Package
    import Package_Manager_Model
    import Path
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Target {
        @Table("targets")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let name: String
            public let kind: String
            public let path: String?
            public let files: Int
            public let lines: Int
            public let concept: String
            public let exposed: Bool
            public let members: Int
            public let gates: String
            public let reads: String

            public init(_ target: Census.Target, revision: Census.Revision.ID, exposed: Bool, members: Cardinal) {
                self.revision = revision.underlying
                package = target.package.underlying
                name = target.name.underlying
                kind = target.kind.rawValue
                path = target.path?.string
                files = Int(clamping: target.files)
                lines = Int(clamping: target.lines)
                concept = Package::Package.Concept(target.name).text
                self.exposed = exposed
                self.members = Int(clamping: members)
                gates = Census.Stored.list(target.gates)
                reads = Census.Stored.list(target.reads)
            }
        }
    }

    extension Census.Target.Record {
        public static func removal(of revisions: [Int]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.revision.in(revisions) }.delete()
        }
    }

    extension Census.Target.Record {
        static func support(_ target: TableColumns) -> some SQL::SQL.Query.Expression<Bool> {
            let suffix = " Test Support"
            // swift-linter:disable:next string utf8 scanning
            // REASON: SQL SUBSTR counts characters, not bytes, so the suffix is counted the same way.
            let length = suffix.unicodeScalars.count
            return target.name.substr(-length).eq(suffix)
        }

        static func regular(_ target: TableColumns) -> some SQL::SQL.Query.Expression<Bool> {
            target.kind.eq("regular") && !support(target)
        }

        static func shipped(_ target: TableColumns) -> some SQL::SQL.Query.Expression<Bool> {
            regular(target) && target.exposed
        }
    }
#endif
