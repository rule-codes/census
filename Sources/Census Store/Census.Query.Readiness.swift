#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged
    public import Census_Rules
    import Census_SQL
    import Git

    extension Census.Query {
        public struct Readiness: Sendable {
            public let repositories: [Census.Repository.ID]

            public init(of repositories: [Census.Repository.ID]) {
                self.repositories = repositories
            }
        }
    }

    extension Census.Query.Readiness: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Readiness] {
            var heads: [Swift.String: Git.Object.ID] = [:]
            var texts: [Swift.String: Swift.String] = [:]
            var names: [Swift.String: Swift.String] = [:]
            for (repository, head) in try Census.Query.Heads().run(connection) {
                if let id = Git.Object.ID(rawValue: head) {
                    heads[repository.underlying.lowercased()] = id
                    texts[repository.underlying.lowercased()] = head
                    names[repository.underlying.lowercased()] = repository.underlying
                }
            }
            let asked = repositories.compactMap { texts[$0.underlying.lowercased()] }
            var checks: [Swift.String: [Census.Check]] = [:]
            var lint: [Swift.String: [Census.Lint]] = [:]
            try SQL::SQL.Batch.forEach(asked) { chunk throws(ISO.`9075`.Error) in
                let named = Swift.Array(chunk)
                for check in try Census.Check.Record.of(heads: named).fetch.all(connection).compactMap(Census.Check.init) {
                    checks[check.repository.underlying.lowercased(), default: []].append(check)
                }
                for count in try Census.Lint.Record.of(heads: named).fetch.all(connection).compactMap(Census.Lint.init) {
                    lint[count.repository.underlying.lowercased(), default: []].append(count)
                }
            }
            var earlier: [Swift.String: [Census.Check]] = [:]
            try SQL::SQL.Batch.forEach(repositories.compactMap { names[$0.underlying.lowercased()] }) { chunk throws(ISO.`9075`.Error) in
                for check in try Census.Check.Record.verdicts(of: Swift.Array(chunk)).fetch.all(connection).compactMap(Census.Check.init) {
                    earlier[check.repository.underlying.lowercased(), default: []].append(check)
                }
            }
            let exceptions = try Census.Query.Exceptions().run(connection)
            return repositories.map { repository in
                let key = repository.underlying.lowercased()
                return Census.Readiness(
                    repository: repository,
                    head: heads[key],
                    checks: checks[key] ?? [],
                    lint: lint[key] ?? [],
                    exceptions: exceptions.filter { $0.repository.underlying.lowercased() == key },
                    earlier: earlier[key] ?? []
                )
            }
        }
    }
#endif
