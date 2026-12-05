#if Reader && Store && Rules
    import Async_Fanout
    import Cardinal
    import Census
    import Census_Reader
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

    /// The reader from end to end, on a fleet made in a temporary directory: two organizations and a package in each,
    /// every repository made by `git init` and one commit. It runs `git` and `swift package dump-package` and reaches no
    /// network: a manifest is evaluated, never resolved.
    @Suite(.timeLimit(.minutes(2))) struct `Census.Reader Tests` {
        static func path(_ text: Swift.String) throws -> File.Path {
            try File.Path(text)
        }

        /// Makes the repository `slug` under `root` holding `files`, and commits them. Its own configuration names the
        /// committer and its origin and signs nothing, so that the machine's configuration decides nothing.
        @discardableResult
        static func repository(
            _ slug: GitHub.Repository.Slug,
            holding files: [(path: Swift.String, text: Swift.String)],
            under root: File.Directory,
            suffix: Swift.String = ""
        ) throws -> Git.Object.ID {
            let directory = try Self.path("\(root.path.string)/\(slug)\(suffix)")
            try File.Directory(directory).create.recursive()
            let git = Git.Client()
            try git.initialize(at: directory, worktree: false ? .omitted : .created)
            try File(try Self.path("\(directory.string)/.git/config")).write.atomic(
                """
                [core]
                \trepositoryformatversion = 0
                \tbare = false
                [user]
                \tname = Invented
                \temail = invented@example.invalid
                [commit]
                \tgpgsign = false
                [remote "origin"]
                \turl = https://github.com/\(slug).git

                """
            )
            for file in files {
                let path = try Self.path("\(directory.string)/\(file.path)")
                if let parent = path.parent { try File.Directory(parent).create.recursive() }
                try File(path).write.atomic(file.text)
            }
            try git.add(files.map(\.path), at: directory)
            return try git.commit(message: "invented", at: directory)
        }

        /// An invented fleet: an atom that takes a composition, a layer up, and names a target for a stratum, and a
        /// composition that owns a top-level type and depends on nothing. A file named `Package.swift` in the atom's
        /// `Sources` is a source file, not a manifest.
        static func fleet(under root: File.Directory) throws -> [Git.Object.ID] {
            [
                try repository(.init(owner: "swift-atoms", name: ".github"), holding: [(".github/metadata.yaml", "# invented\nlayer: atoms\n")], under: root),
                try repository(
                    .init(owner: "swift-atoms", name: "swift-alpha"),
                    holding: [
                        (".github/metadata.yaml", "{class: library}\n"),
                        (
                            "Package.swift",
                            """
                            // swift-tools-version: 6.4
                            import PackageDescription

                            let package = Package(
                                name: "swift-alpha",
                                products: [.library(name: "Alpha", targets: ["Alpha"])],
                                dependencies: [.package(url: "https://github.com/swift-compositions/swift-beta.git", branch: "main")],
                                targets: [
                                    .target(name: "Alpha", dependencies: [.target(name: "Alpha Core"), .product(name: "Beta", package: "swift-beta")]),
                                    .target(name: "Alpha Core"),
                                ]
                            )

                            """
                        ),
                        ("Sources/Alpha/Alpha.swift", "import Beta\n\npublic struct Alpha {\n    public var value: Beta.Value\n}\n"),
                        ("Sources/Alpha Core/Core.swift", "enum Core {}\n"),
                        ("Sources/Alpha/Template/Package.swift", "enum Template {}\n"),
                    ],
                    under: root
                ),
                try repository(.init(owner: "swift-compositions", name: ".github"), holding: [(".github/metadata.yaml", "{layer: compositions}\n")], under: root),
                try repository(
                    .init(owner: "swift-compositions", name: "swift-beta"),
                    holding: [
                        (
                            "Package.swift",
                            """
                            // swift-tools-version: 6.4
                            import PackageDescription

                            let package = Package(
                                name: "swift-beta",
                                products: [.library(name: "Beta", targets: ["Beta"])],
                                targets: [.target(name: "Beta")]
                            )

                            """
                        ),
                        ("Sources/Beta/Beta.swift", "public enum Beta {\n    public struct Value {}\n}\n"),
                    ],
                    under: root
                ),
            ]
        }

        @Test func `a checkout is read into a reading, ingested, and judged`() async throws {
            try await File.Directory.temporary { scratch in
                let root = File.Directory(try Self.path("\(scratch.path.string)/fleet"))
                let commits = try Self.fleet(under: root)
                let (reading, summary) = try await Census.Reader.reading(
                    .init(root: root.path.string, output: "\(scratch.path.string)/output", fanout: .init(jobs: 2)),
                    name: "invented",
                    at: .init(secondsSinceUnixEpoch: 0)
                )

                #expect(
                    reading.revisions.map(\.revision.repository.id) == [
                        "swift-atoms/.github", "swift-atoms/swift-alpha", "swift-compositions/.github", "swift-compositions/swift-beta",
                    ]
                )
                #expect(reading.revisions.map(\.revision.commit) == commits)
                #expect(reading.revisions.map(\.revision.dirty) == [false, false, false, false])
                #expect(reading.revisions.map(\.revision.repository.origin?.description) == reading.revisions.map(\.revision.repository.id.underlying))
                #expect(reading.revisions.map(\.revision.repository.organization) == ["swift-atoms", "swift-atoms", "swift-compositions", "swift-compositions"])
                #expect(reading.revisions.map(\.metadata) == [.init(layer: .atoms), .init(class: .library), .init(layer: .compositions), .init()])

                let alpha = reading.revisions[1]
                #expect(alpha.packages == [.init(id: "swift-atoms/swift-alpha", name: "swift-alpha", tools: .init(major: 6, minor: 4, patch: 0))])
                #expect(alpha.dependencies.map(\.identity) == ["swift-beta"])
                #expect(alpha.dependencies.map(\.kind) == [.url])
                #expect(alpha.products.map(\.name) == ["Alpha"])
                #expect(alpha.targets.map(\.name) == ["Alpha", "Alpha Core"])
                #expect(alpha.targets.map(\.path) == ["Sources/Alpha", "Sources/Alpha Core"])
                #expect(alpha.targets.map(\.files) == [2, 1])
                #expect(alpha.requirements.map(\.provider) == [nil, "swift-beta"])
                #expect(alpha.imports.map(\.module) == ["Beta"])
                #expect(alpha.declarations.map(\.path) == [["Alpha"], ["Template"], ["Core"]])
                #expect(alpha.declarations.map(\.access) == [.public, .internal, .internal])
                #expect(alpha.members.map(\.name) == ["value"])
                #expect(alpha.failures == [])
                #expect(reading.revisions[3].declarations.map(\.path) == [["Beta"], ["Beta", "Value"]])
                #expect(
                    reading.resolved == [
                        .init(
                            package: "swift-atoms/swift-alpha",
                            target: "Alpha",
                            from: ["Alpha"],
                            position: .stored,
                            type: ["Beta", "Value"],
                            declaring: .init(package: "swift-compositions/swift-beta", target: "Beta")
                        )
                    ]
                )
                #expect(reading.unresolved == [])
                #expect(summary.repositories == 4)
                #expect(summary.packages == 2)
                #expect(summary.failures == 0)
                #expect(summary.unread == 0)

                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                #expect(try await store.ingest(reading) == .init(run: 1, stored: 4, known: 0))
                #expect(
                    try await Census.Rules(database).findings() == [
                        .init(rule: .layerDirection, package: "swift-atoms/swift-alpha", detail: "swift-beta"),
                        .init(rule: .layerPlacement, package: "swift-compositions/swift-beta", detail: "atoms"),
                    ]
                )
            }
        }

        /// The fleet of ``fleet(under:)`` after its move into one organization: the same atom and the same composition,
        /// each stating its own layer, under names without `swift-`. No `.github` repository states a layer.
        static func moved(under root: File.Directory) throws -> [Git.Object.ID] {
            [
                try repository(
                    .init(owner: "rule-codes", name: "alpha"),
                    holding: [
                        (".github/metadata.yaml", "{layer: atoms, class: library}\n"),
                        (
                            "Package.swift",
                            """
                            // swift-tools-version: 6.4
                            import PackageDescription

                            let package = Package(
                                name: "alpha",
                                products: [.library(name: "Alpha", targets: ["Alpha"])],
                                dependencies: [.package(url: "https://github.com/rule-codes/beta.git", branch: "main")],
                                targets: [
                                    .target(name: "Alpha", dependencies: [.target(name: "Alpha Core"), .product(name: "Beta", package: "beta")]),
                                    .target(name: "Alpha Core"),
                                ]
                            )

                            """
                        ),
                        ("Sources/Alpha/Alpha.swift", "import Beta\n\npublic struct Alpha {\n    public var value: Beta.Value\n}\n"),
                        ("Sources/Alpha Core/Core.swift", "enum Core {}\n"),
                    ],
                    under: root
                ),
                try repository(
                    .init(owner: "rule-codes", name: "beta"),
                    holding: [
                        (".github/metadata.yaml", "# invented\nlayer: compositions\n"),
                        (
                            "Package.swift",
                            """
                            // swift-tools-version: 6.4
                            import PackageDescription

                            let package = Package(
                                name: "beta",
                                products: [.library(name: "Beta", targets: ["Beta"])],
                                targets: [.target(name: "Beta")]
                            )

                            """
                        ),
                        ("Sources/Beta/Beta.swift", "public enum Beta {\n    public struct Value {}\n}\n"),
                    ],
                    under: root
                ),
            ]
        }

        @Test func `a checkout of one organization is read with each repository's own layer and a name without the prefix, and judged`() async throws {
            try await File.Directory.temporary { scratch in
                let root = File.Directory(try Self.path("\(scratch.path.string)/fleet"))
                let commits = try Self.moved(under: root)
                let (reading, summary) = try await Census.Reader.reading(
                    .init(root: root.path.string, output: "\(scratch.path.string)/output", fanout: .init(jobs: 2)),
                    name: "invented",
                    at: .init(secondsSinceUnixEpoch: 0)
                )

                #expect(reading.revisions.map(\.revision.repository.id) == ["rule-codes/alpha", "rule-codes/beta"])
                #expect(reading.revisions.map(\.revision.commit) == commits)
                #expect(reading.revisions.map(\.revision.repository.organization) == ["rule-codes", "rule-codes"])
                #expect(reading.revisions.map(\.metadata) == [.init(layer: .atoms, class: .library), .init(layer: .compositions)])
                #expect(reading.revisions[0].packages == [.init(id: "rule-codes/alpha", name: "alpha", tools: .init(major: 6, minor: 4, patch: 0))])
                #expect(reading.revisions[0].dependencies.map(\.identity) == ["beta"])
                #expect(reading.revisions[0].requirements.map(\.provider) == [nil, "beta"])
                #expect(reading.resolved.map(\.declaring) == [.init(package: "rule-codes/beta", target: "Beta")])
                #expect(reading.unresolved == [])
                #expect(summary.repositories == 2)
                #expect(summary.packages == 2)
                #expect(summary.failures == 0)
                #expect(summary.unread == 0)

                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                #expect(try await store.ingest(reading) == .init(run: 1, stored: 2, known: 0))
                #expect(
                    try await Census.Rules(database).findings() == [
                        .init(rule: .layerDirection, package: "rule-codes/alpha", detail: "beta"),
                        .init(rule: .layerPlacement, package: "rule-codes/beta", detail: "atoms"),
                    ]
                )
            }
        }

        @Test func `a repository without a commit is refused by name`() async throws {
            try await File.Directory.temporary { scratch in
                let root = File.Directory(try Self.path("\(scratch.path.string)/fleet"))
                let unborn = try Self.path("\(root.path.string)/swift-atoms/swift-alpha")
                try File.Directory(unborn).create.recursive()
                try Git.Client().initialize(at: unborn, worktree: false ? .omitted : .created)
                await #expect(throws: Census.Reader.Error.unborn("swift-atoms/swift-alpha")) {
                    try await Census.Reader.reading(
                        .init(root: root.path.string, output: "\(scratch.path.string)/output", fanout: .init(jobs: 2)),
                        name: "invented",
                        at: .init(secondsSinceUnixEpoch: 0)
                    )
                }
            }
        }
    }
#endif
