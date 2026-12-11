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
        public func record(_ coverage: Census.Coverage) async throws(ISO.`9075`.Error) -> Cardinal {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(coverage, on: connection) }
        }

        public static func record(
            _ coverage: Census.Coverage,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Census.Coverage.Record(coverage)
            let repository = held.repository
            let later = try Census.Coverage.Record.where { $0.repository.eq(repository) && $0.at.gt(held.at) }.fetch.count(connection)
            guard later == 0 else { return 0 }
            try Census.Coverage.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Coverage.Function.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Coverage.Record.insert { held }.execute(connection)
            let rows = coverage.functions.enumerated().map {
                Census.Coverage.Function.Record($0.element, of: coverage.repository, at: Cardinal(UInt($0.offset)))
            }
            var start = rows.startIndex
            while start < rows.endIndex {
                let end = min(start + batch, rows.endIndex)
                try Census.Coverage.Function.Record.insert { Swift.Array(rows[start..<end]) }.execute(connection)
                start = end
            }
            return Cardinal(UInt(rows.count))
        }

        public func coverage(repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Coverage? {
            try await database.read { connection throws(ISO.`9075`.Error) -> Census.Coverage? in
                try Self.coverage(repository: repository, on: connection)
            }
        }

        public static func coverage(
            repository: Census.Repository.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Coverage? {
            let key = repository.underlying.lowercased()
            let rows = try Census.Coverage.Record.where { $0.repository.eq(key) }.fetch.all(connection)
            guard let held = rows.first, let head = Git.Object.ID(rawValue: held.head),
                let state = Census.Check.State(rawValue: held.state)
            else { return nil }
            let functions = try Census.Coverage.Function.Record.where { $0.repository.eq(key) }
                .order(by: \.ordinal)
                .fetch.all(connection)
                .compactMap(Census.Coverage.Function.init)
            return Census.Coverage(
                repository: repository,
                head: head,
                platform: held.platform,
                run: held.run,
                at: held.at,
                state: state,
                lines: held.lines,
                executedLines: held.executedLines,
                passed: held.passed,
                functions: functions
            )
        }
    }

    extension Census.Store {
        public func record(_ conformances: Census.Conformances) async throws(ISO.`9075`.Error) -> Cardinal {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(conformances, on: connection) }
        }

        public static func record(
            _ conformances: Census.Conformances,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Census.Conformances.Record(conformances)
            let repository = held.repository
            let later = try Census.Conformances.Record.where { $0.repository.eq(repository) && $0.at.gt(held.at) }.fetch.count(connection)
            guard later == 0 else { return 0 }
            try Census.Conformances.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Conformances.Answer.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Conformances.Record.insert { held }.execute(connection)
            let rows = conformances.answers.enumerated().map {
                Census.Conformances.Answer.Record($0.element, of: conformances.repository, at: Cardinal(UInt($0.offset)))
            }
            var start = rows.startIndex
            while start < rows.endIndex {
                let end = min(start + batch, rows.endIndex)
                try Census.Conformances.Answer.Record.insert { Swift.Array(rows[start..<end]) }.execute(connection)
                start = end
            }
            return Cardinal(UInt(rows.count))
        }

        public func conformances(repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Conformances? {
            try await database.read { connection throws(ISO.`9075`.Error) -> Census.Conformances? in
                try Self.conformances(repository: repository, on: connection)
            }
        }

        public static func conformances(
            repository: Census.Repository.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Conformances? {
            let key = repository.underlying.lowercased()
            let rows = try Census.Conformances.Record.where { $0.repository.eq(key) }.fetch.all(connection)
            guard let held = rows.first, let head = Git.Object.ID(rawValue: held.head),
                let state = Census.Check.State(rawValue: held.state)
            else { return nil }
            let answers = try Census.Conformances.Answer.Record.where { $0.repository.eq(key) }
                .order(by: \.ordinal)
                .fetch.all(connection)
                .map(Census.Conformances.Answer.init)
            return Census.Conformances(
                repository: repository,
                head: head,
                platform: held.platform,
                run: held.run,
                at: held.at,
                state: state,
                types: held.types,
                answers: answers
            )
        }
    }

    extension Census.Store {
        public func record(_ unused: Census.Unused) async throws(ISO.`9075`.Error) -> Cardinal {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(unused, on: connection) }
        }

        public static func record(
            _ unused: Census.Unused,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Census.Unused.Record(unused)
            let repository = held.repository
            let later = try Census.Unused.Record.where { $0.repository.eq(repository) && $0.at.gt(held.at) }.fetch.count(connection)
            guard later == 0 else { return 0 }
            try Census.Unused.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Unused.Symbol.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Unused.Record.insert { held }.execute(connection)
            let rows = unused.symbols.enumerated().map {
                Census.Unused.Symbol.Record($0.element, of: unused.repository, at: Cardinal(UInt($0.offset)))
            }
            var start = rows.startIndex
            while start < rows.endIndex {
                let end = min(start + batch, rows.endIndex)
                try Census.Unused.Symbol.Record.insert { Swift.Array(rows[start..<end]) }.execute(connection)
                start = end
            }
            return Cardinal(UInt(rows.count))
        }

        public func unused(repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Unused? {
            try await database.read { connection throws(ISO.`9075`.Error) -> Census.Unused? in
                try Self.unused(repository: repository, on: connection)
            }
        }

        public static func unused(
            repository: Census.Repository.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Unused? {
            let key = repository.underlying.lowercased()
            let rows = try Census.Unused.Record.where { $0.repository.eq(key) }.fetch.all(connection)
            guard let held = rows.first, let head = Git.Object.ID(rawValue: held.head) else { return nil }
            let symbols = try Census.Unused.Symbol.Record.where { $0.repository.eq(key) }
                .order(by: \.ordinal)
                .fetch.all(connection)
                .map(Census.Unused.Symbol.init)
            return Census.Unused(
                repository: repository,
                head: head,
                platform: held.platform,
                run: held.run,
                at: held.at,
                dependents: held.dependents.isEmpty ? [] : held.dependents.split(separator: "\n").map(Swift.String.init),
                symbols: symbols
            )
        }
    }
#endif
