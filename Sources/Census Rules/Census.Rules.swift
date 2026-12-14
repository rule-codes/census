#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    import SQL
    public import Tagged

    extension Census {
        @frozen public struct Rules<Database: ISO.`9075`.Reader>: Sendable {
            public let database: Database

            public init(_ database: Database) {
                self.database = database
            }
        }
    }

    extension Census.Rules {
        public func findings(
            of rules: [Census.Rule] = Census.Rule.allCases,
            in run: Census.Run.ID? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Finding] {
            try await Self.findings(self, of: rules, in: run)
        }

        public func traits(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Traits.Derived] {
            try await Self.traits(self, in: run)
        }

        public func burdens(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Burden] {
            try await Self.burdens(self, in: run)
        }

        public func catalogue(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> Census.Catalogue {
            try await Self.catalogue(self, in: run)
        }

        public func entry(of repository: Census.Repository.ID, in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> Census.Catalogue.Entry? {
            try await Self.entry(self, of: repository, in: run)
        }

        public func kinds(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Kind] {
            try await Self.kinds(self, in: run)
        }

        public func work(
            in run: Census.Run.ID? = nil
        ) async throws(ISO.`9075`.Error) -> (findings: [Census.Finding], depths: [Census.Package.ID: Swift.Int]) {
            try await Self.work(self, in: run)
        }

        public func worklist(
            in run: Census.Run.ID? = nil
        ) async throws(ISO.`9075`.Error) -> (findings: [Census.Finding], kinds: [Census.Kind], depths: [Census.Package.ID: Swift.Int]) {
            try await Self.worklist(self, in: run)
        }

        public func thinning(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> Census.Thinning {
            try await Self.thinning(self, in: run)
        }

        public func namesakes(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Namesake] {
            try await Self.namesakes(self, in: run)
        }

        public func settled(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Settled] {
            try await Self.settled(self, in: run)
        }

        public func verdicts() async throws(ISO.`9075`.Error) -> [Census.Verdict] {
            try await Self.verdicts(self)
        }

        public func roles(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Role] {
            try await Self.roles(self, in: run)
        }

        public func shapes(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> Census.Shape.Rows {
            try await Self.shapes(self, in: run)
        }

        public func locks(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> Census.Lock.Report {
            try await Self.locks(self, in: run)
        }
    }

    extension Census.Rules {
        static func findings(
            _ rules: Self,
            of asked: [Census.Rule],
            in run: Census.Run.ID?
        ) async throws(ISO.`9075`.Error) -> [Census.Finding] {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> [Census.Finding] in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return [] }
                if try Census.Query.Derived(run).run(connection) {
                    return try Census.Query.Stored(of: asked, in: run).run(connection)
                }
                return try Census.Query.Findings(of: asked, in: run).run(connection)
            }
        }

        static func traits(_ rules: Self, in run: Census.Run.ID?) async throws(ISO.`9075`.Error) -> [Census.Traits.Derived] {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> [Census.Traits.Derived] in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return [] }
                return try Census.Query.Traits(of: run).run(connection).derived
            }
        }

        static func burdens(_ rules: Self, in run: Census.Run.ID?) async throws(ISO.`9075`.Error) -> [Census.Burden] {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> [Census.Burden] in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return [] }
                return try Census.Query.Traits(of: run).run(connection).burdens
            }
        }

        static func catalogue(_ rules: Self, in run: Census.Run.ID?) async throws(ISO.`9075`.Error) -> Census.Catalogue {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> Census.Catalogue in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return Census.Catalogue([]) }
                if try Census.Query.Derived(run).run(connection) {
                    return try Census.Query.Entries(of: run).run(connection)
                }
                let structure = try Census.Query.Structure(of: run).run(connection)
                return try Census.Query.Catalogue(of: run, graph: structure).run(connection)
            }
        }

        static func entry(
            _ rules: Self,
            of repository: Census.Repository.ID,
            in run: Census.Run.ID?
        ) async throws(ISO.`9075`.Error) -> Census.Catalogue.Entry? {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> Census.Catalogue.Entry? in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return nil }
                if try Census.Query.Derived(run).run(connection) {
                    return try Census.Query.Entry(of: repository, in: run).run(connection)
                }
                let structure = try Census.Query.Structure(of: run).run(connection)
                return try Census.Query.Catalogue(of: run, graph: structure).run(connection).entry(of: repository)
            }
        }

        static func kinds(_ rules: Self, in run: Census.Run.ID?) async throws(ISO.`9075`.Error) -> [Census.Kind] {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> [Census.Kind] in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return [] }
                return try Census.Query.Kinds(in: run).run(connection)
            }
        }

        static func work(
            _ rules: Self,
            in run: Census.Run.ID?
        ) async throws(ISO.`9075`.Error) -> (findings: [Census.Finding], depths: [Census.Package.ID: Swift.Int]) {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> (findings: [Census.Finding], depths: [Census.Package.ID: Swift.Int]) in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return ([], [:]) }
                if try Census.Query.Derived(run).run(connection) {
                    let findings = try Census.Query.Stored(of: Census.Rule.allCases, in: run).run(connection)
                    return (findings, try Census.Query.Depths(of: run).run(connection))
                }
                let graph = try Census.Query.Graph(of: run).run(connection)
                return (try Census.Query.Findings(of: Census.Rule.allCases, in: run, graph: graph).run(connection), graph.depths)
            }
        }

        static func worklist(
            _ rules: Self,
            in run: Census.Run.ID?
        ) async throws(ISO.`9075`.Error) -> (findings: [Census.Finding], kinds: [Census.Kind], depths: [Census.Package.ID: Swift.Int]) {
            try await rules.database.read {
                connection throws(ISO.`9075`.Error) -> (findings: [Census.Finding], kinds: [Census.Kind], depths: [Census.Package.ID: Swift.Int]) in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return ([], [], [:]) }
                let graph = try Census.Query.Graph(of: run).run(connection)
                if try Census.Query.Derived(run).run(connection) {
                    let findings = try Census.Query.Stored(of: Census.Rule.allCases, in: run).run(connection)
                    return (findings, graph.kinds, graph.depths)
                }
                let findings = try Census.Query.Findings(of: Census.Rule.allCases, in: run, graph: graph).run(connection)
                return (findings, graph.kinds, graph.depths)
            }
        }

        static func thinning(_ rules: Self, in run: Census.Run.ID?) async throws(ISO.`9075`.Error) -> Census.Thinning {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> Census.Thinning in
                guard let run = try Census.Query.Latest(or: run).run(connection) else {
                    return Census.Thinning(repositories: [], imports: [])
                }
                return try Census.Query.Thinning(of: run).run(connection)
            }
        }

        static func namesakes(_ rules: Self, in run: Census.Run.ID?) async throws(ISO.`9075`.Error) -> [Census.Namesake] {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> [Census.Namesake] in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return [] }
                return try Census.Query.Namesakes(of: run).run(connection)
            }
        }

        static func settled(_ rules: Self, in run: Census.Run.ID?) async throws(ISO.`9075`.Error) -> [Census.Settled] {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> [Census.Settled] in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return [] }
                return try Census.Query.Settled(of: run).run(connection)
            }
        }

        static func verdicts(_ rules: Self) async throws(ISO.`9075`.Error) -> [Census.Verdict] {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> [Census.Verdict] in
                try Census.Query.Verdicts().run(connection)
            }
        }

        static func roles(_ rules: Self, in run: Census.Run.ID?) async throws(ISO.`9075`.Error) -> [Census.Role] {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> [Census.Role] in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return [] }
                return try Census.Query.Roles(of: run).run(connection)
            }
        }

        static func shapes(_ rules: Self, in run: Census.Run.ID?) async throws(ISO.`9075`.Error) -> Census.Shape.Rows {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> Census.Shape.Rows in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return Census.Shape.Rows(rows: [], unread: []) }
                return try Census.Query.Shapes(of: run).run(connection)
            }
        }

        static func locks(_ rules: Self, in run: Census.Run.ID?) async throws(ISO.`9075`.Error) -> Census.Lock.Report {
            try await rules.database.read { connection throws(ISO.`9075`.Error) -> Census.Lock.Report in
                guard let run = try Census.Query.Latest(or: run).run(connection) else { return Census.Lock.Report(locks: [], unread: []) }
                return try Census.Query.Locks(of: run).run(connection)
            }
        }
    }
#endif
