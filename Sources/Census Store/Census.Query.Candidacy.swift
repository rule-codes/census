#if Store
    import Time
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged
    public import Census_Rules
    import Census_SQL
    import Git

    extension Census.Query {
        public struct Candidacy: Sendable {
            public let repositories: [Census.Repository.ID]

            public init(of repositories: [Census.Repository.ID]) {
                self.repositories = repositories
            }
        }
    }

    extension Census.Query.Candidacy: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Candidacy] {
            var heads: [Swift.String: Git.Object.ID] = [:]
            var read: [Swift.String: Swift.String] = [:]
            for (repository, head) in try Census.Query.Heads().run(connection) {
                guard let id = Git.Object.ID(rawValue: head) else { continue }
                heads[repository.underlying.lowercased()] = id
                read[repository.underlying.lowercased()] = head
            }
            let asked = repositories.compactMap { repository -> (name: Swift.String, head: Swift.String)? in
                let name = repository.underlying.lowercased()
                return read[name].map { (name, $0) }
            }
            var checks: [Swift.String: [Census.Check]] = [:]
            var lint: [Swift.String: [Census.Lint]] = [:]
            try SQL::SQL.Batch.forEach(asked) { chunk throws(ISO.`9075`.Error) in
                try Census.Query.Proceeding().run(connection)
                let named = chunk.map(\.name)
                let headed = chunk.map(\.head)
                let verdicts = try Census.Check.Record.verdicts(of: named).fetch.all(connection)
                var newest: [Swift.String: Swift.Int64] = [:]
                for row in verdicts {
                    let key = "\(row.repository)\u{0}\(row.kind)"
                    newest[key] = Swift.max(newest[key] ?? row.at.seconds, row.at.seconds)
                }
                let latest = verdicts.filter { newest["\($0.repository)\u{0}\($0.kind)"] == $0.at.seconds }
                let rows = try latest + Census.Check.Record.of(heads: headed).fetch.all(connection)
                var seen: Swift.Set<Swift.String> = []
                for row in rows where seen.insert("\(row.repository)\u{0}\(row.head)\u{0}\(row.kind)").inserted {
                    guard let check = Census.Check(row) else { continue }
                    checks[check.repository.underlying.lowercased(), default: []].append(check)
                }
                for count in try Census.Lint.Record.of(heads: headed).fetch.all(connection).compactMap(Census.Lint.init) {
                    lint[count.repository.underlying.lowercased(), default: []].append(count)
                }
            }
            return repositories.map { repository in
                let key = repository.underlying.lowercased()
                return Census.Candidacy(repository: repository, head: heads[key], checks: checks[key] ?? [], lint: lint[key] ?? [])
            }
        }
    }
#endif
