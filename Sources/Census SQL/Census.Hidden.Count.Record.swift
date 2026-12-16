#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Hidden.Count {
        @Table("hiddenCounts")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let functions: Int
            public let hidden: Int
            public let unknown: Int
            public let clean: Int
            public let taskLocal: Int
            public let global: Int
            public let clock: Int
            public let random: Int
            public let environment: Int
            public let files: Int
            public let network: Int
            public let processes: Int
            public let run: String
            public let at: Time.Instant

            public init(_ count: Census.Hidden.Count) {
                repository = count.repository.underlying.lowercased()
                head = count.head.rawValue
                functions = Int(clamping: count.functions)
                hidden = Int(clamping: count.hidden)
                unknown = Int(clamping: count.unknown)
                clean = Int(clamping: count.clean)
                taskLocal = Int(clamping: count.sources.taskLocal)
                global = Int(clamping: count.sources.global)
                clock = Int(clamping: count.sources.clock)
                random = Int(clamping: count.sources.random)
                environment = Int(clamping: count.sources.environment)
                files = Int(clamping: count.sources.files)
                network = Int(clamping: count.sources.network)
                processes = Int(clamping: count.sources.processes)
                run = count.run
                at = count.at
            }
        }
    }

    extension Census.Hidden.Count {
        public init?(_ record: Record) {
            func cardinal(_ value: Int) -> Cardinal? { UInt(exactly: value).map(Cardinal.init) }
            guard
                let head = Git.Object.ID(rawValue: record.head),
                let functions = cardinal(record.functions),
                let hidden = cardinal(record.hidden),
                let unknown = cardinal(record.unknown),
                let clean = cardinal(record.clean),
                let taskLocal = cardinal(record.taskLocal),
                let global = cardinal(record.global),
                let clock = cardinal(record.clock),
                let random = cardinal(record.random),
                let environment = cardinal(record.environment),
                let files = cardinal(record.files),
                let network = cardinal(record.network),
                let processes = cardinal(record.processes)
            else { return nil }
            self.init(
                repository: .init(record.repository),
                head: head,
                functions: functions,
                hidden: hidden,
                unknown: unknown,
                clean: clean,
                sources: .init(
                    taskLocal: taskLocal,
                    global: global,
                    clock: clock,
                    random: random,
                    environment: environment,
                    files: files,
                    network: network,
                    processes: processes
                ),
                run: record.run,
                at: record.at
            )
        }
    }

    extension Census.Hidden.Count.Record {
        public static func of(_ repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }

        public static func latest(of repository: String) -> some SQL::SQL.Statement<Time.Instant?> {
            Self.where { $0.repository.eq(repository) }.select { $0.at.max() }
        }
    }
#endif

#if SQL
    extension Census.Hidden.Count.Record {
        public static func later(than at: Time.Instant, in repositories: [String]) -> some SQL::SQL.Statement<String> {
            Self.where { $0.repository.in(repositories) && $0.at.gt(at) }.group { $0.repository }.select { $0.repository }
        }

        public static func removal(of repositories: [String]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.in(repositories) }.delete()
        }
    }
#endif
