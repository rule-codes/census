#if SQL
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Hidden.Entry {
        @Table("hiddenEntries")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let function: String
            public let sources: String
            public let lines: String
            public let run: String
            public let at: Time.Instant

            public init(_ entry: Census.Hidden.Entry) {
                repository = entry.repository.underlying.lowercased()
                head = entry.head.rawValue
                function = entry.function
                sources = entry.sources.joined(separator: ",")
                lines = entry.lines.joined(separator: "\n")
                run = entry.run
                at = entry.at
            }
        }
    }

    extension Census.Hidden.Entry {
        public init?(_ record: Record) {
            guard let head = Git.Object.ID(rawValue: record.head) else { return nil }
            self.init(
                repository: .init(record.repository),
                head: head,
                function: record.function,
                sources: record.sources.split(separator: ",").map(String.init),
                lines: record.lines.split(separator: "\n").map(String.init),
                run: record.run,
                at: record.at
            )
        }
    }

    extension Census.Hidden.Entry.Record {
        public static func of(_ repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }
    }
#endif

#if SQL
    extension Census.Hidden.Entry.Record {
        public static func later(than at: Time.Instant, in repositories: [String]) -> some SQL::SQL.Statement<String> {
            Self.where { $0.repository.in(repositories) && $0.at.gt(at) }.group { $0.repository }.select { $0.repository }
        }

        public static func removal(of repositories: [String]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.in(repositories) }.delete()
        }
    }
#endif
