#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Thinning: Sendable {
            public let run: Census.Run.ID

            public init(of run: Census.Run.ID) {
                self.run = run
            }
        }
    }

    extension Census.Query.Thinning: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Thinning {
            let targets = try Census.Thinning.Target.statement(of: run).fetch.all(connection).compactMap(Census.Thinning.Target.init)
            let imports = try Census.Thinning.Import.statement(of: run).fetch.all(connection).map(Census.Thinning.Import.init)
            var libraryModules: [Swift.String: Census.Package.ID] = [:]
            for row in try Census.Thinning.Library.statement(of: run).fetch.all(connection) {
                libraryModules[row.module] = Census.Package.ID(row.package)
            }
            let depths =
                try Census.Query.Derived(run).run(connection)
                ? try Census.Query.Depths(of: run).run(connection)
                : try Census.Query.Structure(of: run).run(connection).depths
            return Census.Thinning(targets: targets, imports: imports, libraries: libraryModules, depths: depths)
        }
    }
#endif
