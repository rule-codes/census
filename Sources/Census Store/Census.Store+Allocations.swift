#if Store
    public import Census
    import Census_SQL
    import Git
    public import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    import Tagged
    import Time

    extension Census.Store {
        /// Puts the allocation counts of `sweep` in the place of those held, for each repository whose allocations it
        /// checked or counted, when no count, and no `allocations` check, held of that repository is of a later sweep. So a count that fell away
        /// is gone, and a count of a repository with no public call leaves it none.
        static func replaceAllocations(
            of sweep: Census.Sweep,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            var repositories = Swift.Set(sweep.gates.filter { $0.kind == .allocations }.map { $0.repository.underlying.lowercased() })
            repositories.formUnion(sweep.counts.map { $0.repository.underlying.lowercased() })
            repositories.formUnion(sweep.uncounted.map { $0.repository.underlying.lowercased() })
            for repository in repositories.sorted() {
                try proceed()
                let counted = try Census.Allocation.Count.Record.where { $0.repository.eq(repository) }.select { $0.at.max() }
                    .fetch.one(connection).flatMap { $0 }
                let uncounted = try Census.Allocation.Uncounted.Record.where { $0.repository.eq(repository) }.select { $0.at.max() }
                    .fetch.one(connection).flatMap { $0 }
                let checked = try Census.Check.Record.where { $0.repository.eq(repository) && $0.kind.eq(Census.Check.Kind.allocations.rawValue) }
                    .select { $0.at.max() }
                    .fetch.one(connection).flatMap { $0 }
                let latest = [counted, uncounted, checked].compactMap { $0 }.map(\.seconds).max()
                if let latest, latest > sweep.at.seconds { continue }
                try #sql(
                    """
                    DELETE FROM \(Census.Allocation.Count.Record.self) WHERE "repository" = \(bind: repository)
                    """,
                    as: Void.self
                )
                .execute(connection)
                try #sql(
                    """
                    DELETE FROM \(Census.Allocation.Uncounted.Record.self) WHERE "repository" = \(bind: repository)
                    """,
                    as: Void.self
                )
                .execute(connection)
                try insert(
                    sweep.counts.filter { $0.repository.underlying.lowercased() == repository }.map(Census.Allocation.Count.Record.init),
                    on: connection
                )
                try insert(
                    sweep.uncounted.filter { $0.repository.underlying.lowercased() == repository }.map(Census.Allocation.Uncounted.Record.init),
                    on: connection
                )
            }
        }

        /// Puts the hop counts of `sweep` in the place of those held, for each repository whose hops it checked, when no
        /// count, and no `hops` check, held of that repository is of a later sweep.
        static func replaceHops(
            of sweep: Census.Sweep,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            var repositories = Swift.Set(sweep.gates.filter { $0.kind == .hops }.map { $0.repository.underlying.lowercased() })
            repositories.formUnion(sweep.hops.map { $0.repository.underlying.lowercased() })
            for repository in repositories.sorted() {
                try proceed()
                let counted = try Census.Hop.Count.Record.where { $0.repository.eq(repository) }.select { $0.at.max() }
                    .fetch.one(connection).flatMap { $0 }
                let checked = try Census.Check.Record.where { $0.repository.eq(repository) && $0.kind.eq(Census.Check.Kind.hops.rawValue) }
                    .select { $0.at.max() }
                    .fetch.one(connection).flatMap { $0 }
                let latest = [counted, checked].compactMap { $0 }.map(\.seconds).max()
                if let latest, latest > sweep.at.seconds { continue }
                try #sql(
                    """
                    DELETE FROM \(Census.Hop.Count.Record.self) WHERE "repository" = \(bind: repository)
                    """,
                    as: Void.self
                )
                .execute(connection)
                try insert(
                    sweep.hops.filter { $0.repository.underlying.lowercased() == repository }.map(Census.Hop.Count.Record.init),
                    on: connection
                )
            }
        }

        /// The latest allocation count of every repository, or of `repository` alone, by repository, target and call;
        /// with the latest hop count of each, by repository.
        public func allocations(repository: Census.Repository.ID? = nil) async throws(ISO.`9075`.Error) -> Census.Allocations {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let name = repository?.underlying.lowercased()
                let countRows: [Census.Allocation.Count.Record]
                let uncountedRows: [Census.Allocation.Uncounted.Record]
                let hopRows: [Census.Hop.Count.Record]
                if let name {
                    countRows = try Census.Allocation.Count.Record.where { $0.repository.eq(name) }.fetch.all(connection)
                    uncountedRows = try Census.Allocation.Uncounted.Record.where { $0.repository.eq(name) }.fetch.all(connection)
                    hopRows = try Census.Hop.Count.Record.where { $0.repository.eq(name) }.fetch.all(connection)
                } else {
                    countRows = try Census.Allocation.Count.Record.fetch.all(connection)
                    uncountedRows = try Census.Allocation.Uncounted.Record.fetch.all(connection)
                    hopRows = try Census.Hop.Count.Record.fetch.all(connection)
                }
                let counts = countRows.compactMap(Census.Allocation.Count.init)
                let uncounted = uncountedRows.compactMap(Census.Allocation.Uncounted.init)
                func precedes(_ first: [Swift.String], _ second: [Swift.String]) -> Swift.Bool {
                    for (a, b) in zip(first, second) where a != b { return a.utf8.lexicographicallyPrecedes(b.utf8) }
                    return false
                }
                return Census.Allocations(
                    counts: counts.sorted { precedes([$0.repository.underlying, $0.target, $0.call], [$1.repository.underlying, $1.target, $1.call]) },
                    uncounted: uncounted.sorted {
                        precedes([$0.repository.underlying, $0.reason, $0.target, $0.declaration], [$1.repository.underlying, $1.reason, $1.target, $1.declaration])
                    },
                    hops: hopRows.compactMap(Census.Hop.Count.init).sorted { $0.repository.underlying.utf8.lexicographicallyPrecedes($1.repository.underlying.utf8) }
                )
            }
        }

        /// Whether each of `repositories` is ready for its tag at the head the latest run holds of it, from every check
        /// and lint count made of that head; in the order given.
        public func readiness(of repositories: [Census.Repository.ID]) async throws(ISO.`9075`.Error) -> [Census.Readiness] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                var heads: [Swift.String: Git.Object.ID] = [:]
                for (repository, head) in try Self.heads(on: connection) {
                    if let id = Git.Object.ID(rawValue: head) { heads[repository.underlying.lowercased()] = id }
                }
                let asked = repositories.compactMap { heads[$0.underlying.lowercased()]?.rawValue }
                var checks: [Swift.String: [Census.Check]] = [:]
                var lint: [Swift.String: [Census.Lint]] = [:]
                var start = asked.startIndex
                while start < asked.endIndex {
                    let end = min(start + Self.batch, asked.endIndex)
                    let named = asked[start..<end].map { head -> ISO.`9075`.Fragment in "\(bind: head)" }.joined(separator: ", ")
                    let checkRows = try #sql(
                        """
                        SELECT c."repository", c."head", c."kind", c."state", c."since", c."detail", c."run", c."at"
                        FROM \(Census.Check.Record.self) c WHERE c."head" IN (\(named))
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
                        FROM \(Census.Lint.Record.self) l WHERE l."head" IN (\(named))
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
                    return Census.Readiness(repository: repository, head: heads[key], checks: checks[key] ?? [], lint: lint[key] ?? [])
                }
            }
        }
    }
#endif
