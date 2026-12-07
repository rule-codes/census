#if Inventory
    public import Census
    import GitHub
    import Package
    import Package_Manager_Model
    import Tagged
    import Text
    public import Time
    import Version

    extension Census.Run.Reading {
        /// The run an inventory's tables describe: each repository at its head, with the facts of its packages. A package
        /// row must name a repository of the run, and every other row a package of the run. Text becomes a list or a path
        /// here, once: a flat row holds a path dotted and a list joined. A repository's `layer` is the layer its own
        /// metadata states: its own, or, on an organization's `.github` repository, the one of the organization's
        /// repositories that state none.
        public init(_ tables: Census.Inventory.Tables, name: Swift.String, at: Time.Instant) throws(Census.Inventory.Error) {
            var revisions: [Census.Revision.Facts] = []
            var repositories: [Swift.String: Int] = [:]
            for row in tables.rows(.repositories) {
                let path = try row.string("path")
                let origin = try row.string("origin")
                let description = try row.string("description")
                repositories[path] = revisions.count
                revisions.append(
                    .init(
                        revision: .init(
                            repository: .init(
                                id: .init(path),
                                origin: GitHub.Repository.Slug(origin),
                                organization: .init(try row.string("organization"))
                            ),
                            commit: try row.commit("head"),
                            dirty: try row.bool("dirty")
                        ),
                        metadata: try Self.metadata(of: row),
                        description: description.isEmpty ? nil : description
                    )
                )
            }

            var packages: [Swift.String: Int] = [:]
            for row in tables.rows(.packages) {
                let package = try row.string("package")
                guard let index = repositories[try row.string("repository")] else {
                    throw .orphan(row.table, row: row.index, package)
                }
                packages[package] = index
                guard let tools = Version.Tools(parsing: try row.string("tools_version")) else {
                    throw .column(row.table, row: row.index, "tools_version")
                }
                revisions[index].packages.append(
                    .init(id: .init(package), name: .init(try row.string("name")), isNested: try row.bool("nested"), tools: tools)
                )
            }
            func home(_ row: Census.Inventory.Row) throws(Census.Inventory.Error) -> (Census.Package.ID, Int) {
                let package = try row.string("package")
                guard let index = packages[package] else { throw .orphan(row.table, row: row.index, package) }
                return (.init(package), index)
            }

            for row in tables.rows(.packageDependencies) {
                let (package, index) = try home(row)
                revisions[index].dependencies.append(
                    .init(
                        package: package,
                        identity: .init(try row.string("identity")),
                        kind: try row.word("kind"),
                        location: try row.string("location"),
                        requirement: try row.string("requirement"),
                        traits: try row.names("traits"),
                        conditions: try row.names("conditions")
                    )
                )
            }
            for row in tables.rows(.products) {
                let (package, index) = try home(row)
                revisions[index].products.append(
                    .init(
                        package: package,
                        name: .init(try row.string("name")),
                        kind: try Self.kind(of: row),
                        targets: try row.names("targets").map { .init($0) }
                    )
                )
            }
            for row in tables.rows(.targets) {
                let (package, index) = try home(row)
                revisions[index].targets.append(
                    .init(
                        package: package,
                        name: .init(try row.string("target")),
                        kind: try row.word("kind"),
                        path: try row.string("path").isEmpty ? nil : try row.path("path"),
                        files: try row.cardinal("files"),
                        lines: try row.cardinal("lines"),
                        gates: try row.names("gates"),
                        reads: try row.names("reads")
                    )
                )
            }
            for row in tables.rows(.types) {
                let (package, index) = try home(row)
                revisions[index].declarations.append(
                    .init(
                        package: package,
                        target: .init(try row.string("target")),
                        path: try Self.path(of: row),
                        kind: try row.word("kind"),
                        access: try row.word("access"),
                        generics: try row.names("generic_parameters"),
                        associated: try row.names("associated_types"),
                        cases: try row.int("cases") < 0 ? nil : try row.cardinal("cases"),
                        stored: try row.cardinal("stored_properties"),
                        inherits: try row.types("inherits"),
                        aliased: try row.string("aliased"),
                        isInExtension: try row.bool("in_extension"),
                        requirements: try row.string("where_clause"),
                        module: try row.string("module_selector"),
                        condition: try row.string("condition"),
                        file: try row.path("file"),
                        line: try row.line("line")
                    )
                )
            }
            for row in tables.rows(.traits) {
                let (package, index) = try home(row)
                revisions[index].traits.append(
                    .init(
                        package: package,
                        name: try row.string("name"),
                        enables: try row.names("enables")
                    )
                )
            }
            for row in tables.rows(.requirements) {
                let (package, index) = try home(row)
                revisions[index].requirements.append(
                    .init(
                        package: package,
                        target: .init(try row.string("target")),
                        kind: try row.word("kind"),
                        name: try row.string("name"),
                        provider: try row.string("dependency_package").isEmpty ? nil : .init(try row.string("dependency_package")),
                        platforms: try row.names("platforms"),
                        traits: try row.names("traits")
                    )
                )
            }
            for row in tables.rows(.imports) {
                let (package, index) = try home(row)
                revisions[index].imports.append(
                    .init(
                        package: package,
                        target: .init(try row.string("target")),
                        module: try row.string("module"),
                        access: try row.string("access").isEmpty ? nil : try row.word("access"),
                        isExported: try row.bool("exported"),
                        attributes: try row.names("attributes"),
                        condition: try row.string("condition"),
                        files: try row.cardinal("files")
                    )
                )
            }
            for row in tables.rows(.extensions) {
                let (package, index) = try home(row)
                revisions[index].extensions.append(
                    .init(
                        package: package,
                        target: .init(try row.string("target")),
                        extended: try row.declared("extended"),
                        module: try row.string("module_selector"),
                        conformances: try row.types("conformances"),
                        requirements: try row.string("where_clause"),
                        surface: try row.cardinal("public_members"),
                        nested: try row.cardinal("nested_types"),
                        condition: try row.string("condition"),
                        file: try row.path("file"),
                        line: try row.line("line")
                    )
                )
            }
            for row in tables.rows(.members) {
                let (package, index) = try home(row)
                let parameters = try row.types("parameter_types", separator: ", ")
                guard parameters.count == (try row.int("parameters")) else {
                    throw .column(row.table, row: row.index, "parameter_types")
                }
                let names = try row.names("parameter_names")
                guard names.count == parameters.count else { throw .column(row.table, row: row.index, "parameter_names") }
                let defaults =
                    parameters.isEmpty
                    ? [] : try row.string("parameter_defaults").split(separator: "\n", omittingEmptySubsequences: false).map(Swift.String.init)
                guard defaults.count == parameters.count else {
                    throw .column(row.table, row: row.index, "parameter_defaults")
                }
                revisions[index].members.append(
                    .init(
                        package: package,
                        target: .init(try row.string("target")),
                        owner: try row.declared("owner"),
                        isInExtension: try row.bool("in_extension"),
                        kind: try row.word("kind"),
                        name: try row.string("name"),
                        access: try row.word("access"),
                        isStatic: try row.bool("static"),
                        isMutating: try row.bool("mutating"),
                        isAsync: try row.bool("async"),
                        thrown: try row.string("throws"),
                        generics: try row.names("generic_parameters"),
                        parameters: parameters,
                        names: names,
                        defaults: defaults,
                        result: try row.string("result"),
                        isStored: try row.bool("stored"),
                        condition: try row.string("condition"),
                        file: try row.path("file"),
                        line: try row.line("line")
                    )
                )
            }
            for row in tables.rows(.memberUses) {
                let (package, index) = try home(row)
                revisions[index].uses.append(
                    .init(
                        package: package,
                        target: .init(try row.string("target")),
                        name: try row.string("name"),
                        count: try row.cardinal("count")
                    )
                )
            }
            for row in tables.rows(.references) {
                let (package, index) = try home(row)
                revisions[index].references.append(
                    .init(
                        package: package,
                        target: .init(try row.string("target")),
                        from: try row.declared("from"),
                        member: try row.string("member"),
                        written: .init(written: try row.string("written")),
                        position: try row.word("position"),
                        isGeneric: try row.bool("generic_parameter"),
                        count: try row.cardinal("count")
                    )
                )
            }
            for row in tables.rows(.failures) {
                let package = try row.string("package")
                guard let index = Self.enclosing(package, in: repositories) else {
                    throw .orphan(row.table, row: row.index, package)
                }
                revisions[index].failures.append(.init(package: .init(package), reason: try row.string("reason")))
            }
            var resolved: [Census.Reference.Resolved] = []
            for row in tables.rows(.resolvedReferences) {
                let (package, _) = try home(row)
                resolved.append(
                    .init(
                        package: package,
                        target: .init(try row.string("target")),
                        from: try row.declared("from"),
                        position: try row.word("position"),
                        type: try row.declared("type_path"),
                        declaring: .init(package: .init(try row.string("type_package")), target: .init(try row.string("type_target"))),
                        isAmbiguous: try row.bool("ambiguous"),
                        count: try row.cardinal("count")
                    )
                )
            }
            var unresolved: [Census.Reference.Unresolved] = []
            for row in tables.rows(.unresolvedReferences) {
                let (package, _) = try home(row)
                unresolved.append(
                    .init(
                        package: package,
                        target: .init(try row.string("target")),
                        written: .init(written: try row.string("written")),
                        count: try row.cardinal("count")
                    )
                )
            }
            self.init(name: name, at: at, revisions: revisions, resolved: resolved, unresolved: unresolved)
        }

        /// The path a `types` row declares. Its `name` column is its last component as written, so a name that holds a
        /// dot is kept whole; the names before it are the dotted rest.
        static func path(of row: Census.Inventory.Row) throws(Census.Inventory.Error) -> Census.Declaration.Path {
            let (path, name) = (try row.string("path"), try row.string("name"))
            if path == name { return .init([name]) }
            guard path.hasSuffix("." + name) else { throw .column(row.table, row: row.index, "name") }
            return .init(Census.Declaration.Path(dotted: path.dropLast(name.count + 1)).components + [name])
        }

        /// What a `repositories` row says its revision's metadata states. An empty column states nothing; a word that is
        /// no layer or no class, and a destination without `pre-institute` or the reverse, is refused.
        static func metadata(of row: Census.Inventory.Row) throws(Census.Inventory.Error) -> Census.Revision.Metadata {
            let (layer, name, destination) = (try row.string("layer"), try row.string("class"), try row.string("destination"))
            let unread = try row.string("metadata_unread")
            var metadata = Census.Revision.Metadata(
                governs: try row.names("governs").map { .init($0) },
                unread: unread.isEmpty ? nil : unread
            )
            if !layer.isEmpty {
                guard let stated = Census.Layer(rawValue: layer) else { throw .column(row.table, row: row.index, "layer") }
                metadata.layer = stated
            }
            if name.isEmpty {
                guard destination.isEmpty else { throw .column(row.table, row: row.index, "destination") }
            } else {
                guard let stated = Census.Repository.Word(rawValue: name) else {
                    throw .column(row.table, row: row.index, "class")
                }
                guard let `class` = Census.Repository.Class(stated, destination: destination.isEmpty ? nil : .init(destination)) else {
                    throw .column(row.table, row: row.index, "destination")
                }
                metadata.class = `class`
            }
            return metadata
        }

        /// The kind a `products` row states: a library with how it is linked, or an executable or a plugin with nothing
        /// in `library_type`.
        static func kind(of row: Census.Inventory.Row) throws(Census.Inventory.Error) -> Package::Package.Manifest.Product.Kind {
            let (kind, library) = (try row.string("kind"), try row.string("library_type"))
            switch kind {
            case "library": return .library(try row.word("library_type"))
            case "executable" where library.isEmpty: return .executable
            case "plugin" where library.isEmpty: return .plugin
            case "executable", "plugin": throw .column(row.table, row: row.index, "library_type")
            default: throw .column(row.table, row: row.index, "kind")
            }
        }

        /// The repository a package path lies in: the one with the longest path that is the package's or a directory
        /// above it. A package that failed has no row of its own to say.
        static func enclosing(_ package: Swift.String, in repositories: [Swift.String: Int]) -> Int? {
            var best: (length: Int, index: Int)?
            for (path, index) in repositories where package == path || package.hasPrefix(path + "/") {
                if best.map({ path.count > $0.length }) ?? true { best = (path.count, index) }
            }
            return best?.index
        }
    }
#endif
