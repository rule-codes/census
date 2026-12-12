#if Store
    public import Cardinal
    public import Census
    import Census_SQL
    import Git
    public import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    import Tagged
    import Time

    extension Census.Store {
        public func candidacy(of repositories: [Census.Repository.ID]) async throws(ISO.`9075`.Error) -> [Census.Candidacy] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Candidacy] in
                var heads: [Swift.String: Git.Object.ID] = [:]
                var read: [Swift.String: Swift.String] = [:]
                for (repository, head) in try Self.heads(on: connection) {
                    guard let id = Git.Object.ID(rawValue: head) else { continue }
                    heads[repository.underlying.lowercased()] = id
                    read[repository.underlying.lowercased()] = head
                }
                let asked = repositories.compactMap { repository -> (name: Swift.String, head: Swift.String)? in
                    let name = repository.underlying.lowercased()
                    return read[name].map { (name, $0) }
                }
                let verdicts = Census.Check.State.allCases.filter(\.isVerdict)
                    .map { state -> ISO.`9075`.Fragment in "\(bind: state.description)" }
                    .joined(separator: ", ")
                var checks: [Swift.String: [Census.Check]] = [:]
                var lint: [Swift.String: [Census.Lint]] = [:]
                var start = asked.startIndex
                while start < asked.endIndex {
                    try Self.proceed()
                    let end = min(start + Self.batch, asked.endIndex)
                    let named = asked[start..<end].map { each -> ISO.`9075`.Fragment in "\(bind: each.name)" }.joined(separator: ", ")
                    let headed = asked[start..<end].map { each -> ISO.`9075`.Fragment in "\(bind: each.head)" }.joined(separator: ", ")
                    let checkRows = try #sql(
                        """
                        SELECT c."repository", c."head", c."kind", c."state", c."since", c."detail", c."run", c."at"
                        FROM \(Census.Check.Record.self) c
                        WHERE c."repository" IN (\(named)) AND c."state" IN (\(verdicts)) AND c."at" = (
                            SELECT MAX(l."at") FROM \(Census.Check.Record.self) l
                            WHERE l."repository" = c."repository" AND l."kind" = c."kind" AND l."state" IN (\(verdicts))
                        )
                        UNION
                        SELECT c."repository", c."head", c."kind", c."state", c."since", c."detail", c."run", c."at"
                        FROM \(Census.Check.Record.self) c WHERE c."head" IN (\(headed))
                        """,
                        as: Census.Check.Record.self
                    )
                    .fetch.all(connection)
                    for check in checkRows.compactMap(Census.Check.init) {
                        checks[check.repository.underlying.lowercased(), default: []].append(check)
                    }
                    let lintRows = try #sql(
                        """
                        SELECT l."repository", l."head", l."tool", l."measured", l."findings", l."notes", l."run", l."at"
                        FROM \(Census.Lint.Record.self) l WHERE l."head" IN (\(headed))
                        """,
                        as: Census.Lint.Record.self
                    )
                    .fetch.all(connection)
                    for count in lintRows.compactMap(Census.Lint.init) {
                        lint[count.repository.underlying.lowercased(), default: []].append(count)
                    }
                    start = end
                }
                return repositories.map { repository in
                    let key = repository.underlying.lowercased()
                    return Census.Candidacy(repository: repository, head: heads[key], checks: checks[key] ?? [], lint: lint[key] ?? [])
                }
            }
        }

        public func request(_ requests: [Census.Check.Request]) async throws(ISO.`9075`.Error) -> Cardinal {
            let rows = requests.map(Census.Check.Request.Record.init)
            return try await database.write { connection throws(ISO.`9075`.Error) -> Cardinal in
                let held = Swift.Set(try Census.Check.Request.Record.fetch.all(connection).map { "\($0.repository)\u{0}\($0.head)\u{0}\($0.kind)" })
                var seen = held
                let new = rows.filter { seen.insert("\($0.repository)\u{0}\($0.head)\u{0}\($0.kind)").inserted }
                try Self.insert(new, on: connection)
                return Cardinal(Swift.UInt(new.count))
            }
        }

        public func requests() async throws(ISO.`9075`.Error) -> [Census.Check.Request] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                try Census.Check.Request.Record.fetch.all(connection).compactMap(Census.Check.Request.init).sorted { $0.at.seconds < $1.at.seconds }
            }
        }
    }
#endif
