#if Reader && Store && Rules
    import Cardinal
    import Census
    import Census_Inventory
    import Census_Rules
    import Census_Store
    import Git
    import GitHub
    import Package
    import Package_Manager
    import Package_Manager_Model
    import Path
    import SQLite
    import Tagged
    import Testing
    import Text
    import Time
    import Version

    @testable import Census_Reader

    @Suite(.timeLimit(.minutes(1))) struct `Census.Reader.Assembly Tests` {
        /// What the reader holds after reading one invented repository, before it assembles it: a molecule named for
        /// nothing it vends, with one target of one file.
        static func assembly() throws -> Census.Reader.Assembly {
            let commit = try #require(Git.Object.ID(rawValue: "000000000000000000000000000000000000000b"))
            let target = Package.Manifest.Target(name: "Beta", kind: .regular)
            let sources = Census.Reader.Sources(package: 0, manifest: target, path: "Sources/Beta", files: ["Beta.swift"])
            let manifest = Census.Reader.Manifest(
                path: "swift-molecules/swift-alpha-beta",
                repository: "swift-molecules/swift-alpha-beta",
                evaluation: .init(
                    name: "swift-alpha-beta",
                    toolsVersion: .init(major: 6, minor: 4, patch: 0),
                    products: [.init(name: "Beta", kind: .library(.automatic), targets: ["Beta"])],
                    targets: [target]
                ),
                sources: [sources]
            )
            let source = """
                public enum Beta {
                    public struct Gamma<Element> {
                        var elements: [Element]
                    }
                }
                extension Beta.Gamma: Sendable where Element: Sendable {
                    public func delta(_ other: Beta.Gamma<Element>, limit: Int) -> Beta { .init() }
                }
                """
            let facts = Census.Reader.Walker.facts(
                source: source,
                at: .init(package: "swift-molecules/swift-alpha-beta", target: "Beta", file: "Sources/Beta/Beta.swift")
            )
            return .init(
                root: "/invented",
                revisions: [
                    .init(
                        revision: .init(
                            repository: .init(
                                id: "swift-molecules/swift-alpha-beta",
                                origin: .init(owner: "swift-molecules", name: "swift-alpha-beta"),
                                organization: "swift-molecules"
                            ),
                            commit: commit
                        )
                    ),
                    .init(
                        revision: .init(
                            repository: .init(id: "swift-molecules/.github", origin: .init(owner: "swift-molecules", name: ".github"), organization: "swift-molecules"),
                            commit: commit
                        ),
                        metadata: .init(yaml: "{layer: molecules}")
                    ),
                ],
                manifests: [manifest],
                sources: [sources],
                files: [(0, "Beta.swift", facts)],
                failures: [(path: "swift-molecules/swift-alpha-beta/Examples", reason: "invented")]
            )
        }

        @Test func `what was read is assembled into the census's own values`() throws {
            let (reading, summary) = try Self.assembly().reading(name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            let facts = try #require(reading.revisions.first)
            #expect(reading.revisions.map(\.metadata.layer) == [nil, .molecules])
            #expect(facts.packages == [.init(id: "swift-molecules/swift-alpha-beta", name: "swift-alpha-beta", tools: .init(major: 6, minor: 4, patch: 0))])
            #expect(facts.products == [.init(package: "swift-molecules/swift-alpha-beta", name: "Beta", targets: ["Beta"])])
            #expect(facts.targets == [.init(package: "swift-molecules/swift-alpha-beta", name: "Beta", path: "Sources/Beta", files: 1, lines: 8)])
            #expect(facts.declarations.map(\.path) == [["Beta"], ["Beta", "Gamma"]])
            #expect(facts.declarations.map(\.generics) == [[], ["Element"]])
            #expect(facts.declarations.map(\.file) == ["Sources/Beta/Beta.swift", "Sources/Beta/Beta.swift"])
            #expect(facts.extensions.map(\.extended) == [["Beta", "Gamma"]])
            #expect(facts.extensions.map(\.conformances) == [["Sendable"]])
            #expect(facts.members.map(\.name) == ["elements", "delta(_:limit:)"])
            #expect(facts.members.map(\.parameters) == [[], ["Beta.Gamma<Element>", "Int"]])
            #expect(facts.failures == [.init(package: "swift-molecules/swift-alpha-beta/Examples", reason: "invented")])
            #expect(reading.resolved.map(\.type.description).sorted() == ["Beta", "Beta.Gamma", "Beta.Gamma"])
            #expect(reading.resolved.allSatisfy { $0.declaring == .init(package: "swift-molecules/swift-alpha-beta", target: "Beta") })
            #expect(reading.unresolved.map(\.written.description).sorted() == ["Element", "Int", "Sendable"])
            #expect(summary.types == 2)
            #expect(summary.members == 2)
            #expect(summary.failures == 1)
        }

        @Test func `a reading is exported as flat tables, a path dotted and a list joined`() throws {
            let (reading, _) = try Self.assembly().reading(name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            let tables = Census.Inventory.Tables(reading)
            #expect(
                Swift.String(decoding: tables.bytes(of: .members), as: Swift.UTF8.self) == """
                    [
                    {"package":"swift-molecules/swift-alpha-beta","target":"Beta","owner":"Beta.Gamma","in_extension":false,"kind":"var","name":"elements","access":"internal","static":false,"mutating":false,"async":false,"throws":"","generic_parameters":"","parameters":0,"parameter_types":"","parameter_names":"","parameter_defaults":"","result":"[Element]","stored":true,"condition":"","file":"Sources/Beta/Beta.swift","line":3},
                    {"package":"swift-molecules/swift-alpha-beta","target":"Beta","owner":"Beta.Gamma","in_extension":true,"kind":"func","name":"delta(_:limit:)","access":"public","static":false,"mutating":false,"async":false,"throws":"","generic_parameters":"","parameters":2,"parameter_types":"Beta.Gamma<Element>, Int","parameter_names":"other,limit","parameter_defaults":"\\n","result":"Beta","stored":false,"condition":"","file":"Sources/Beta/Beta.swift","line":7}
                    ]

                    """
            )
            #expect(Swift.String(decoding: tables.bytes(of: .traits), as: Swift.UTF8.self) == "[\n]\n")
            let imported = try Census.Run.Reading(tables, name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            #expect(imported == reading)
        }

        @Test func `a package in no repository is refused`() throws {
            var assembly = try Self.assembly()
            assembly.manifests[0].repository = ""
            #expect(throws: Census.Reader.Error.unversioned("swift-molecules/swift-alpha-beta")) {
                try assembly.reading(name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            }
        }

        @Test func `a reading is ingested as it is, and the rules answer over it`() async throws {
            let (reading, _) = try Self.assembly().reading(name: "invented", at: .init(secondsSinceUnixEpoch: 0))
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            _ = try await store.ingest(reading)
            #expect(
                try await Census.Rules(database).findings() == [
                    .init(rule: .unreadManifest, package: "swift-molecules/swift-alpha-beta/Examples", detail: "invented")
                ]
            )
        }
    }
#endif
