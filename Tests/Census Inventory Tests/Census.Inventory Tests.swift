#if Inventory && Store && Rules
    import Cardinal
    import Census
    import Census_Inventory
    import Census_Rules
    import Census_Store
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
        /// A tiny invented run, as `institute inventory` writes it: an atom that depends on a molecule.
        static let text: [Census.Inventory.Table: Swift.String] = [
            .repositories: """
            [
            {"path":"swift-atoms/swift-alpha","origin":"swift-atoms/swift-alpha","organization":"swift-atoms","layer":"","head":"000000000000000000000000000000000000000a","dirty":false,"class":"","destination":"","metadata_unread":"","governs":"","description":"An invented atom."},
            {"path":"swift-molecules/swift-alpha-beta","origin":"swift-molecules/swift-alpha-beta","organization":"swift-molecules","layer":"","head":"000000000000000000000000000000000000000b","dirty":false,"class":"library","destination":"","metadata_unread":"","governs":"","description":""},
            {"path":"invented/swift-delta","origin":"","organization":"invented","layer":"","head":"000000000000000000000000000000000000000c","dirty":true,"class":"pre-institute","destination":"swift-molecules","metadata_unread":"","governs":"","description":""},
            {"path":"swift-atoms/.github","origin":"swift-atoms/.github","organization":"swift-atoms","layer":"atoms","head":"000000000000000000000000000000000000000d","dirty":false,"class":"none","destination":"","metadata_unread":"","governs":"swift-atoms,swift-molecules","description":""},
            {"path":"swift-molecules/.github","origin":"swift-molecules/.github","organization":"swift-molecules","layer":"molecules","head":"000000000000000000000000000000000000000e","dirty":false,"class":"","destination":"","metadata_unread":"invented: unread","governs":"","description":""}
            ]
            """,
            .packages: """
            [
            {"package":"swift-atoms/swift-alpha","repository":"swift-atoms/swift-alpha","name":"swift-alpha","nested":false,"tools_version":"6.4.0","targets":2,"products":1},
            {"package":"swift-atoms/swift-alpha/Benchmarks","repository":"swift-atoms/swift-alpha","name":"Benchmarks","nested":true,"tools_version":"6.4.0","targets":0,"products":0},
            {"package":"swift-molecules/swift-alpha-beta","repository":"swift-molecules/swift-alpha-beta","name":"swift-alpha-beta","nested":false,"tools_version":"6.4.0","targets":1,"products":1}
            ]
            """,
            .packageDependencies: """
            [
            {"package":"swift-atoms/swift-alpha","identity":"swift-alpha-beta","kind":"url","location":"https://github.com/swift-molecules/swift-alpha-beta.git","requirement":"branch main","traits":"default","conditions":""}
            ]
            """,
            .products: """
            [
            {"package":"swift-atoms/swift-alpha","name":"Alpha","kind":"library","library_type":"automatic","targets":"Alpha"},
            {"package":"swift-molecules/swift-alpha-beta","name":"Alpha Beta","kind":"library","library_type":"automatic","targets":"Alpha Beta"}
            ]
            """,
            .targets: """
            [
            {"package":"swift-atoms/swift-alpha","target":"Alpha","kind":"regular","path":"Sources/Alpha","files":1,"lines":7,"gates":"","reads":""},
            {"package":"swift-atoms/swift-alpha","target":"Alpha Tests","kind":"test","path":"Tests/Alpha Tests","files":1,"lines":9,"gates":"","reads":""},
            {"package":"swift-molecules/swift-alpha-beta","target":"Alpha Beta","kind":"regular","path":"Sources/Alpha Beta","files":1,"lines":5,"gates":"","reads":""}
            ]
            """,
            .traits: #"[{"package":"swift-atoms/swift-alpha","name":"Invented","enables":""}]"#,
            .requirements: #"[{"package":"swift-atoms/swift-alpha","target":"Alpha","kind":"product","name":"Alpha Beta","dependency_package":"swift-alpha-beta","platforms":"","traits":""}]"#,
            .imports: #"[{"package":"swift-atoms/swift-alpha","target":"Alpha","module":"Alpha_Beta","access":"public","exported":false,"attributes":"","condition":"","files":1}]"#,
            .extensions:
                #"[{"package":"swift-atoms/swift-alpha","target":"Alpha","extended":"Alpha","module_selector":"","conformances":"Sendable","where_clause":"","public_members":1,"nested_types":0,"condition":"","file":"Sources/Alpha/Alpha.swift","line":9}]"#,
            .members:
                #"[{"package":"swift-atoms/swift-alpha","target":"Alpha","owner":"Alpha","in_extension":true,"kind":"func","name":"beta(_:)","access":"public","static":true,"mutating":false,"async":false,"throws":"Error","generic_parameters":"","parameters":1,"parameter_types":"Int","parameter_names":"count","parameter_defaults":"1","result":"Alpha","stored":false,"condition":"","file":"Sources/Alpha/Alpha.swift","line":10}]"#,
            .memberUses: #"[{"package":"swift-atoms/swift-alpha","target":"Alpha","name":"beta(_:)","count":2}]"#,
            .references: #"[{"package":"swift-atoms/swift-alpha","target":"Alpha","from":"Alpha","member":"beta(_:)","written":"Alpha.Beta","position":"return","generic_parameter":false,"count":1}]"#,
            .resolvedReferences:
                #"[{"package":"swift-atoms/swift-alpha","target":"Alpha","from":"Alpha","position":"return","type_path":"Alpha.Beta","type_target":"Alpha Beta","type_package":"swift-molecules/swift-alpha-beta","ambiguous":false,"count":1}]"#,
            .unresolvedReferences: #"[{"package":"swift-atoms/swift-alpha","target":"Alpha","written":"Int","count":1}]"#,
            .failures: #"[{"package":"swift-atoms/swift-alpha/Examples/Broken","reason":"invented"}]"#,
            .types: """
            [
            {"id":1,"package":"swift-atoms/swift-alpha","target":"Alpha","path":"Alpha","name":"Alpha","kind":"enum","access":"public","generic_parameters":"","associated_types":"","cases":2,"stored_properties":0,"inherits":"Sendable","aliased":"","in_extension":false,"where_clause":"","module_selector":"","condition":"","file":"Sources/Alpha/Alpha.swift","line":3},
            {"id":2,"package":"swift-molecules/swift-alpha-beta","target":"Alpha Beta","path":"Alpha.Beta","name":"Beta","kind":"struct","access":"public","generic_parameters":"","associated_types":"","cases":-1,"stored_properties":1,"inherits":"","aliased":"","in_extension":true,"where_clause":"Tag: Sendable","module_selector":"","condition":"","file":"Sources/Alpha Beta/Alpha.Beta.swift","line":4}
            ]
            """,
        ]

        @Test func `tables become a reading: each repository at its head with its packages' facts`() throws {
            let reading = try Census.Run.Reading(Census.Inventory.Tables(text: Self.text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            #expect(
                reading.revisions.map(\.revision.repository.id) == [
                    "swift-atoms/swift-alpha", "swift-molecules/swift-alpha-beta", "invented/swift-delta", "swift-atoms/.github",
                    "swift-molecules/.github",
                ]
            )
            #expect(reading.revisions.map(\.metadata.layer) == [nil, nil, nil, .atoms, .molecules])
            #expect(
                reading.revisions.map(\.metadata.class) == [nil, .library, .preInstitute(destination: "swift-molecules"), Census.Repository.Class.none, nil]
            )
            #expect(reading.revisions.map(\.metadata.unread) == [nil, nil, nil, nil, "invented: unread"])
            #expect(reading.revisions.map(\.description) == ["An invented atom.", nil, nil, nil, nil])
            #expect(reading.revisions.prefix(3).map(\.revision.repository.origin?.description) == ["swift-atoms/swift-alpha", "swift-molecules/swift-alpha-beta", nil])
            #expect(reading.revisions.map(\.revision.dirty) == [false, false, true, false, false])
            #expect(reading.revisions.map(\.revision.commit.rawValue.last) == ["a", "b", "c", "d", "e"])
            #expect(reading.revisions.map(\.packages.count) == [2, 1, 0, 0, 0])
            #expect(reading.revisions[0].packages.map(\.isNested) == [false, true])
            #expect(reading.revisions.map(\.targets.count) == [2, 1, 0, 0, 0])
            #expect(
                reading.revisions[0].declarations == [
                    .init(
                        package: "swift-atoms/swift-alpha",
                        target: "Alpha",
                        path: "Alpha",
                        kind: .enum,
                        cases: 2,
                        inherits: ["Sendable"],
                        file: "Sources/Alpha/Alpha.swift",
                        line: 3
                    )
                ]
            )
            #expect(reading.revisions[1].declarations.map(\.isInExtension) == [true])
            #expect(reading.revisions[1].declarations.map(\.requirements) == ["Tag: Sendable"])
            #expect(reading.revisions[0].members.map(\.names) == [["count"]])
            #expect(reading.revisions[0].members.map(\.defaults) == [["1"]])
            #expect(reading.revisions[0].references.map(\.member) == ["beta(_:)"])
            #expect(reading.revisions.map(\.metadata.governs) == [[], [], [], ["swift-atoms", "swift-molecules"], []])
            #expect(reading.revisions[0].members.map(\.name) == ["beta(_:)"])
            #expect(reading.revisions[0].members.map(\.thrown) == ["Error"])
            #expect(reading.revisions[0].failures == [.init(package: "swift-atoms/swift-alpha/Examples/Broken", reason: "invented")])
            #expect(reading.resolved.map(\.declaring.package) == ["swift-molecules/swift-alpha-beta"])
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
                .init(package: "swift-atoms/swift-alpha", target: "Alpha", written: .init(chain: ["Alpha", "Beta"]), count: 2),
                .init(package: "swift-atoms/swift-alpha", target: "Alpha", written: .init(chain: ["Alpha.Beta"]), count: 3),
            ]
            #expect(reading.revisions[0].references[0] != reading.revisions[0].references[1])
            let exported = Swift.String(decoding: Census.Inventory.Tables(reading).bytes(of: .references), as: Swift.UTF8.self)
            #expect(
                exported == """
                    [
                    {"package":"swift-atoms/swift-alpha","target":"Alpha","from":"","member":"","written":"Alpha.Beta","position":"body","generic_parameter":false,"count":5}
                    ]

                    """
            )
        }

        @Test func `a list of types is split outside brackets`() throws {
            var text = Self.text
            text[.members] =
                #"[{"package":"swift-atoms/swift-alpha","target":"Alpha","owner":"Alpha","in_extension":true,"kind":"func","name":"beta(_:_:_:)","access":"public","static":true,"mutating":false,"async":false,"throws":"","generic_parameters":"K,V","parameters":3,"parameter_types":"[K: V], (K, V) -> Result<K, V>, Int","parameter_names":"map,transform,count","parameter_defaults":"[:]\n\n0","result":"","stored":false,"condition":"","file":"Sources/Alpha/Alpha.swift","line":10}]"#
            let reading = try Census.Run.Reading(Census.Inventory.Tables(text: text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            #expect(reading.revisions[0].members.map(\.parameters) == [["[K: V]", "(K, V) -> Result<K, V>", "Int"]])
            #expect(reading.revisions[0].members.map(\.generics) == [["K", "V"]])
            #expect(reading.revisions[0].members.map(\.names) == [["map", "transform", "count"]])
            #expect(reading.revisions[0].members.map(\.defaults) == [["[:]", "", "0"]])
        }

        @Test func `a member whose types do not count to its parameters is refused`() throws {
            var text = Self.text
            text[.members] =
                #"[{"package":"swift-atoms/swift-alpha","target":"Alpha","owner":"Alpha","in_extension":true,"kind":"func","name":"beta(_:)","access":"public","static":true,"mutating":false,"async":false,"throws":"","generic_parameters":"","parameters":2,"parameter_types":"Int","parameter_names":"count","parameter_defaults":"","result":"","stored":false,"condition":"","file":"Sources/Alpha/Alpha.swift","line":10}]"#
            #expect(throws: Census.Inventory.Error.column(.members, row: 0, "parameter_types")) {
                try Census.Run.Reading(Census.Inventory.Tables(text: text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            }
        }

        @Test func `a type's name keeps a dot its path cannot show`() throws {
            var text = Self.text
            text[.types] =
                #"[{"id":1,"package":"swift-atoms/swift-alpha","target":"Alpha","path":"Alpha.Beta.Gamma","name":"Beta.Gamma","kind":"struct","access":"public","generic_parameters":"","associated_types":"","cases":-1,"stored_properties":0,"inherits":"","aliased":"","in_extension":false,"where_clause":"","module_selector":"","condition":"","file":"Sources/Alpha/Alpha.swift","line":3}]"#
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
                    .init(rule: .unreadManifest, package: "swift-atoms/swift-alpha/Examples/Broken", detail: "invented")
                ]
            )
        }

        @Test(arguments: [
            ("layer", "nucleons"), ("class", "library-ish"), ("destination", "swift-atoms"),
        ])
        func `metadata that states no layer, no class or a destination out of place is refused`(_ column: Swift.String, _ value: Swift.String) throws {
            var text = Self.text
            text[.repositories] = #"""
                [{"path":"swift-atoms/swift-alpha","origin":"swift-atoms/swift-alpha","organization":"swift-atoms","layer":"","head":"000000000000000000000000000000000000000a","dirty":false,"class":"","destination":"","metadata_unread":"","governs":"","description":""}]
                """#.replacing(#""\#(column)":"""#, with: #""\#(column)":"\#(value)""#)
            for table in Census.Inventory.Table.allCases where table != .repositories { text[table] = "[]" }
            #expect(throws: Census.Inventory.Error.column(.repositories, row: 0, column)) {
                try Census.Run.Reading(Census.Inventory.Tables(text: text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            }
        }

        @Test func `pre-institute without a destination is refused`() throws {
            var text = Self.text
            text[.repositories] =
                #"[{"path":"invented/swift-delta","origin":"","organization":"invented","layer":"","head":"000000000000000000000000000000000000000c","dirty":true,"class":"pre-institute","destination":"","metadata_unread":"","governs":"","description":""}]"#
            for table in Census.Inventory.Table.allCases where table != .repositories { text[table] = "[]" }
            #expect(throws: Census.Inventory.Error.column(.repositories, row: 0, "destination")) {
                try Census.Run.Reading(Census.Inventory.Tables(text: text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            }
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
            text[.targets] = #"[{"package":"swift-atoms/swift-alpha","target":"Alpha","kind":"regular","path":"Sources/Alpha","files":"1","lines":7,"gates":"","reads":""}]"#
            #expect(throws: Census.Inventory.Error.column(.targets, row: 0, "files")) {
                try Census.Run.Reading(Census.Inventory.Tables(text: text), name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            }
        }

        @Test func `a fact of a package the run does not hold is refused`() throws {
            var text = Self.text
            text[.products] = #"[{"package":"swift-atoms/swift-omega","name":"Omega","kind":"library","library_type":"automatic","targets":"Omega"}]"#
            #expect(throws: Census.Inventory.Error.orphan(.products, row: 0, "swift-atoms/swift-omega")) {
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
