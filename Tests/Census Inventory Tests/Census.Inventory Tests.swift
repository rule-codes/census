#if Inventory && Store && Rules
    import Cardinal
    import Census
    import Census_Inventory
    import Census_Rules
    import Census_Store
    import Census_Test_Support
    import File_System
    import File_System_Test_Support
    import Git
    import GitHub
    import Package
    import Package_Manager_Model
    import Path
    import SQLite
    import Tagged
    import Testing
    import Text
    import Time
    import Version

    @Suite(.timeLimit(.minutes(1))) struct `Census.Inventory Tests` {
        static let text: [Census.Inventory.Table: Swift.String] = [
            .repositories: """
            [
            {"path":"invented/swift-alpha","origin":"invented/swift-alpha","organization":"invented","head":"000000000000000000000000000000000000000a","dirty":false,"description":"An invented atom."},
            {"path":"invented/swift-alpha-beta","origin":"invented/swift-alpha-beta","organization":"invented","head":"000000000000000000000000000000000000000b","dirty":false,"description":""},
            {"path":"invented/swift-delta","origin":"","organization":"invented","head":"000000000000000000000000000000000000000c","dirty":true,"description":""},
            {"path":"invented/.github","origin":"invented/.github","organization":"invented","head":"000000000000000000000000000000000000000d","dirty":false,"description":""},
            {"path":"invented/swift-epsilon","origin":"invented/swift-epsilon","organization":"invented","head":"000000000000000000000000000000000000000e","dirty":false,"description":""}
            ]
            """,
            .packages: """
            [
            {"package":"invented/swift-alpha","repository":"invented/swift-alpha","name":"swift-alpha","nested":false,"tools_version":"6.4.0","targets":2,"products":1},
            {"package":"invented/swift-alpha-beta","repository":"invented/swift-alpha-beta","name":"swift-alpha-beta","nested":false,"tools_version":"6.4.0","targets":1,"products":1},
            {"package":"invented/swift-alpha/Benchmarks","repository":"invented/swift-alpha","name":"Benchmarks","nested":true,"tools_version":"6.4.0","targets":0,"products":0}
            ]
            """,
            .packageDependencies: """
            [
            {"package":"invented/swift-alpha","identity":"swift-alpha-beta","kind":"url","location":"https://github.com/invented/swift-alpha-beta.git","requirement":"branch main","traits":"default","conditions":""}
            ]
            """,
            .products: """
            [
            {"package":"invented/swift-alpha","name":"Alpha","kind":"library","library_type":"automatic","targets":"Alpha"},
            {"package":"invented/swift-alpha-beta","name":"Alpha Beta","kind":"library","library_type":"automatic","targets":"Alpha Beta"}
            ]
            """,
            .targets: """
            [
            {"package":"invented/swift-alpha","target":"Alpha","kind":"regular","path":"Sources/Alpha","files":1,"lines":7,"gates":"","reads":""},
            {"package":"invented/swift-alpha","target":"Alpha Tests","kind":"test","path":"Tests/Alpha Tests","files":1,"lines":9,"gates":"","reads":""},
            {"package":"invented/swift-alpha-beta","target":"Alpha Beta","kind":"regular","path":"Sources/Alpha Beta","files":1,"lines":5,"gates":"","reads":""}
            ]
            """,
            .traits: #"[{"package":"invented/swift-alpha","name":"Invented","enables":""}]"#,
            .requirements: #"[{"package":"invented/swift-alpha","target":"Alpha","kind":"product","name":"Alpha Beta","dependency_package":"swift-alpha-beta","platforms":"","traits":""}]"#,
            .imports: #"[{"package":"invented/swift-alpha","target":"Alpha","module":"Alpha_Beta","access":"public","exported":false,"attributes":"","condition":"","files":1}]"#,
            .extensions:
                #"[{"package":"invented/swift-alpha","target":"Alpha","extended":"Alpha","module_selector":"","conformances":"Sendable","where_clause":"","public_members":1,"nested_types":0,"condition":"","file":"Sources/Alpha/Alpha.swift","line":9}]"#,
            .members:
                #"[{"package":"invented/swift-alpha","target":"Alpha","owner":"Alpha","in_extension":true,"kind":"func","name":"beta(_:)","access":"public","static":true,"mutating":false,"async":false,"throws":"Error","generic_parameters":"","parameters":1,"parameter_types":"Int","parameter_names":"count","parameter_defaults":"1","result":"Alpha","stored":false,"logic":false,"condition":"","file":"Sources/Alpha/Alpha.swift","line":10}]"#,
            .locks:
                #"[{"package":"invented/swift-alpha","target":"Alpha Tests","owner":"Alpha.Holder","name":"state","type":"Mutex","reason":"read from a synchronous callback","file":"Tests/Alpha Tests/Holder.swift","line":4}]"#,
            .memberUses: #"[{"package":"invented/swift-alpha","target":"Alpha","name":"beta(_:)","count":2}]"#,
            .references: #"[{"package":"invented/swift-alpha","target":"Alpha","from":"Alpha","member":"beta(_:)","written":"Alpha.Beta","position":"return","generic_parameter":false,"count":1}]"#,
            .resolvedReferences:
                #"[{"package":"invented/swift-alpha","target":"Alpha","from":"Alpha","member":"","position":"return","type_path":"Alpha.Beta","type_target":"Alpha Beta","type_package":"invented/swift-alpha-beta","ambiguous":false,"count":1}]"#,
            .unresolvedReferences: #"[{"package":"invented/swift-alpha","target":"Alpha","written":"Int","count":1}]"#,
            .failures: #"[{"package":"invented/swift-alpha/Examples/Broken","reason":"invented"}]"#,
            .types: """
            [
            {"id":1,"package":"invented/swift-alpha","target":"Alpha","path":"Alpha","name":"Alpha","kind":"enum","access":"public","generic_parameters":"","associated_types":"","cases":2,"stored_properties":0,"inherits":"Sendable","aliased":"","in_extension":false,"frozen":false,"stays_unfrozen":false,"where_clause":"","module_selector":"","condition":"","file":"Sources/Alpha/Alpha.swift","line":3},
            {"id":2,"package":"invented/swift-alpha-beta","target":"Alpha Beta","path":"Alpha.Beta","name":"Beta","kind":"struct","access":"public","generic_parameters":"","associated_types":"","cases":-1,"stored_properties":1,"inherits":"","aliased":"","in_extension":true,"frozen":true,"stays_unfrozen":false,"where_clause":"Tag: Sendable","module_selector":"","condition":"","file":"Sources/Alpha Beta/Alpha.Beta.swift","line":4}
            ]
            """,
        ]

        @Test func `tables become a reading: each repository at its head with its packages' facts`() throws {
            let reading = try Census.Run.Reading(Census.Inventory.Tables(text: Self.text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            #expect(
                reading.revisions.map(\.revision.repository.id) == [
                    "invented/swift-alpha", "invented/swift-alpha-beta", "invented/swift-delta", "invented/.github",
                    "invented/swift-epsilon",
                ]
            )
            #expect(reading.revisions.allSatisfy { $0.class == nil })
            #expect(reading.revisions.map(\.description) == ["An invented atom.", nil, nil, nil, nil])
            #expect(reading.revisions.prefix(3).map(\.revision.repository.origin?.description) == ["invented/swift-alpha", "invented/swift-alpha-beta", nil])
            #expect(reading.revisions.map(\.revision.dirty) == [false, false, true, false, false])
            #expect(reading.revisions.map(\.revision.commit.rawValue.last) == ["a", "b", "c", "d", "e"])
            #expect(reading.revisions.map(\.packages.count) == [2, 1, 0, 0, 0])
            #expect(reading.revisions[0].packages.map(\.isNested) == [false, true])
            #expect(reading.revisions.map(\.targets.count) == [2, 1, 0, 0, 0])
            let file = try Path::Path(validating: "Sources/Alpha/Alpha.swift")
            #expect(
                reading.revisions[0].declarations == [
                    .init(
                        package: "invented/swift-alpha",
                        target: "Alpha",
                        path: "Alpha",
                        kind: .enum,
                        cases: 2,
                        inherits: ["Sendable"],
                        file: file,
                        line: 3
                    )
                ]
            )
            #expect(reading.revisions[1].declarations.map(\.isInExtension) == [true])
            #expect(reading.revisions[1].declarations.map(\.requirements) == ["Tag: Sendable"])
            #expect(reading.revisions[0].members.map(\.names) == [["count"]])
            #expect(reading.revisions[0].members.map(\.defaults) == [["1"]])
            #expect(reading.revisions[0].references.map(\.member) == ["beta(_:)"])
            #expect(reading.revisions[0].members.map(\.name) == ["beta(_:)"])
            #expect(reading.revisions[0].members.map(\.thrown) == ["Error"])
            #expect(
                reading.revisions[0].locks == [
                    .init(
                        package: "invented/swift-alpha",
                        target: "Alpha Tests",
                        owner: "Alpha.Holder",
                        name: "state",
                        type: "Mutex",
                        reason: "read from a synchronous callback",
                        file: try Path::Path(validating: "Tests/Alpha Tests/Holder.swift"),
                        line: 4
                    )
                ]
            )
            #expect(reading.revisions[0].failures == [.init(package: "invented/swift-alpha/Examples/Broken", reason: "invented")])
            #expect(reading.resolved.map(\.declaring.package) == ["invented/swift-alpha-beta"])
            #expect(reading.unresolved.map(\.written) == ["Int"])
            #expect(reading.revisions[0].members.map(\.parameters) == [["Int"]])
            #expect(reading.revisions[0].references.map(\.written.chain) == [["Alpha", "Beta"]])
            #expect(reading.revisions[0].products.map(\.targets) == [["Alpha"]])
        }

        @Test(arguments: Census.Inventory.Table.allCases)
        func `a reading is exported as the tables it was imported from`(_ table: Census.Inventory.Table) throws {
            let imported = try Census.Inventory.Tables(text: Self.text)
            let reading = try Census.Run.Reading(imported, name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            let exported = Census.Inventory.Tables(reading)
            #expect(Swift.String(decoding: exported.bytes(of: table), as: Swift.UTF8.self) == Swift.String(decoding: imported.bytes(of: table), as: Swift.UTF8.self))
        }

        @Test func `rows that read alike are exported as one row with their counts added`() throws {
            var reading = try Census.Run.Reading(Census.Inventory.Tables(text: Self.text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            reading.revisions[0].references = [
                .init(package: "invented/swift-alpha", target: "Alpha", written: .init(chain: ["Alpha", "Beta"]), count: 2),
                .init(package: "invented/swift-alpha", target: "Alpha", written: .init(chain: ["Alpha.Beta"]), count: 3),
            ]
            #expect(reading.revisions[0].references[0] != reading.revisions[0].references[1])
            let exported = Swift.String(decoding: Census.Inventory.Tables(reading).bytes(of: .references), as: Swift.UTF8.self)
            #expect(
                exported == """
                    [
                    {"package":"invented/swift-alpha","target":"Alpha","from":"","member":"","written":"Alpha.Beta","position":"body","generic_parameter":false,"count":5}
                    ]

                    """
            )
        }

        @Test func `a list of types is split outside brackets`() throws {
            var text = Self.text
            text[.members] =
                #"[{"package":"invented/swift-alpha","target":"Alpha","owner":"Alpha","in_extension":true,"kind":"func","name":"beta(_:_:_:)","access":"public","static":true,"mutating":false,"async":false,"throws":"","generic_parameters":"K,V","parameters":3,"parameter_types":"[K: V], (K, V) -> Result<K, V>, Int","parameter_names":"map,transform,count","parameter_defaults":"[:]\n\n0","result":"","stored":false,"logic":false,"condition":"","file":"Sources/Alpha/Alpha.swift","line":10}]"#
            let reading = try Census.Run.Reading(Census.Inventory.Tables(text: text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            #expect(reading.revisions[0].members.map(\.parameters) == [["[K: V]", "(K, V) -> Result<K, V>", "Int"]])
            #expect(reading.revisions[0].members.map(\.generics) == [["K", "V"]])
            #expect(reading.revisions[0].members.map(\.names) == [["map", "transform", "count"]])
            #expect(reading.revisions[0].members.map(\.defaults) == [["[:]", "", "0"]])
        }

        @Test func `a member whose types do not count to its parameters is refused`() throws {
            var text = Self.text
            text[.members] =
                #"[{"package":"invented/swift-alpha","target":"Alpha","owner":"Alpha","in_extension":true,"kind":"func","name":"beta(_:)","access":"public","static":true,"mutating":false,"async":false,"throws":"","generic_parameters":"","parameters":2,"parameter_types":"Int","parameter_names":"count","parameter_defaults":"","result":"","stored":false,"logic":false,"condition":"","file":"Sources/Alpha/Alpha.swift","line":10}]"#
            #expect(throws: Census.Inventory.Error.column(.members, row: 0, "parameter_types")) {
                try Census.Run.Reading(Census.Inventory.Tables(text: text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            }
        }

        @Test func `a type's name keeps a dot its path cannot show`() throws {
            var text = Self.text
            text[.types] =
                #"[{"id":1,"package":"invented/swift-alpha","target":"Alpha","path":"Alpha.Beta.Gamma","name":"Beta.Gamma","kind":"struct","access":"public","generic_parameters":"","associated_types":"","cases":-1,"stored_properties":0,"inherits":"","aliased":"","in_extension":false,"frozen":false,"stays_unfrozen":false,"where_clause":"","module_selector":"","condition":"","file":"Sources/Alpha/Alpha.swift","line":3}]"#
            let reading = try Census.Run.Reading(Census.Inventory.Tables(text: text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            #expect(reading.revisions[0].declarations.map(\.path) == [.init(["Alpha", "Beta.Gamma"])])
        }

        @Test func `a tables directory is ingested into a store, and the rules answer over it`() async throws {
            let reading = try File.Directory.temporary { directory in
                for (table, text) in Self.text {
                    try File(directory.path / File.Path.Component("\(table.rawValue).json")).write.atomic(text)
                }
                return try Census.Run.Reading(Census.Inventory.Tables(directory: directory.path), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            }
            #expect(reading == (try Census.Run.Reading(Census.Inventory.Tables(text: Self.text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))))

            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            try await store.state(classes: [
                ("invented/swift-alpha", .atom), ("invented/swift-alpha-beta", .atom), ("invented/swift-delta", .preInstitute),
                ("invented/.github", .control),
            ])
            #expect(try await store.ingest(reading) == .init(run: 1, stored: 5, known: 0))
            #expect(try await store.ingest(reading) == .init(run: 2, stored: 1, known: 4))
            #expect(
                try await store.tally()
                    == .init(
                        revisions: 6,
                        packages: 3,
                        dependencies: 1,
                        products: 2,
                        targets: 3,
                        declarations: 2,
                        traits: 1,
                        requirements: 1,
                        imports: 1,
                        failures: 1
                    )
            )
            #expect(
                try await Census.Rules(database).findings() == [
                    .init(rule: .unreadManifest, package: "invented/swift-alpha/Examples/Broken", detail: "invented")
                ]
            )
        }

        @Test(arguments: [
            (Census.Inventory.Table.types, #""kind":"enum""#, #""kind":"union""#, "kind"),
            (.types, #""access":"public""#, #""access":"open""#, "access"),
            (.types, #""line":3"#, #""line":-3"#, "line"),
            (.targets, #""kind":"regular""#, #""kind":"irregular""#, "kind"),
            (.products, #""kind":"library""#, #""kind":"framework""#, "kind"),
            (.products, #""library_type":"automatic""#, #""library_type":"shared""#, "library_type"),
            (.packageDependencies, #""kind":"url""#, #""kind":"ftp""#, "kind"),
            (.requirements, #""kind":"product""#, #""kind":"module""#, "kind"),
            (.members, #""kind":"func""#, #""kind":"method""#, "kind"),
            (.imports, #""access":"public""#, #""access":"exported""#, "access"),
            (.references, #""position":"return""#, #""position":"anywhere""#, "position"),
            (.packages, #""tools_version":"6.4.0""#, #""tools_version":"six""#, "tools_version"),
        ])
        func `a word outside its vocabulary is refused`(_ table: Census.Inventory.Table, _ stated: Swift.String, _ other: Swift.String, _ column: Swift.String) throws {
            var text = Self.text
            let original = try #require(text[table])
            #expect(original.contains(stated))
            text[table] = Swift.String(original.replacing(stated, with: other, maxReplacements: 1))
            #expect(throws: Census.Inventory.Error.column(table, row: 0, column)) {
                try Census.Run.Reading(Census.Inventory.Tables(text: text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            }
        }

        @Test func `an owner GitHub no longer knows leaves the inventory, even in a listing of public repositories`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            let alpha = GitHub.Repository.Slug(owner: "renamed", name: "alpha")
            let beta = GitHub.Repository.Slug(owner: "renamed", name: "beta")
            let placed = [alpha, beta].map { Census.Placement(repository: $0, visibility: .public, archived: false) }
            _ = try await store.state([(beta, .init(class: .atom))], placing: placed, at: .init(secondsSinceUnixEpoch: 1))
            let listing = try Census.Placement.Listing(
                parsing: Array(
                    #"{"owners":["invented"],"gone":["renamed"],"at":2,"complete":false,"placements":[{"repository":"invented/beta","visibility":"public","archived":false}]}"#.utf8
                )
            )
            #expect(listing.gone == ["renamed"])
            _ = try await store.place(listing)
            let held = try await store.placements()
            #expect(held.map(\.repository) == [.init(owner: "invented", name: "beta")])
            #expect(held.map(\.statement) == [.init(class: .atom)])
        }

        @Test func `a directory without a table is unreadable`() throws {
            try File.Directory.temporary { directory in
                #expect {
                    try Census.Inventory.Tables(directory: directory.path)
                } throws: { error in
                    guard case .unreadable(.repositories, _) = error as? Census.Inventory.Error else { return false }
                    return true
                }
            }
        }

        @Test func `a row without a column is refused, never defaulted`() throws {
            var text = Self.text
            text[.targets] = #"[{"package":"invented/swift-alpha","target":"Alpha","kind":"regular","path":"Sources/Alpha","files":"1","lines":7,"gates":"","reads":""}]"#
            #expect(throws: Census.Inventory.Error.column(.targets, row: 0, "files")) {
                try Census.Run.Reading(Census.Inventory.Tables(text: text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            }
        }

        @Test func `a fact of a package the run does not hold is refused`() throws {
            var text = Self.text
            text[.products] = #"[{"package":"invented/swift-omega","name":"Omega","kind":"library","library_type":"automatic","targets":"Omega"}]"#
            #expect(throws: Census.Inventory.Error.orphan(.products, row: 0, "invented/swift-omega")) {
                try Census.Run.Reading(Census.Inventory.Tables(text: text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            }
        }

        @Test func `text that is no array of rows is malformed`() {
            #expect(throws: Census.Inventory.Error.malformed(.types, "not an array")) {
                try Census.Inventory.Tables(text: [.types: "{}"])
            }
        }
    }
#endif
