#if SQL
    public import Census
    import Path
    public import SQL
    import SQL_Macros
    public import Tagged
    import Text

    extension Census.Lock {
        // UNFROZEN: A row of a table whose columns are still being designed.
        @Table("locks")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let target: String
            public let owner: String
            public let name: String
            public let type: String
            public let reason: String
            public let file: String
            public let line: Int

            public init(_ lock: Census.Lock, revision: Census.Revision.ID) {
                self.revision = revision.underlying
                package = lock.package.underlying
                target = lock.target.underlying
                owner = lock.owner.description
                name = lock.name
                type = lock.type
                reason = lock.reason
                file = lock.file.string
                line = Int(clamping: lock.line.underlying)
            }
        }
    }

    extension Census.Lock.Record {
        public static func removal(of revisions: [Int]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.revision.in(revisions) }.delete()
        }
    }
#endif
