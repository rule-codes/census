#if Store && Rules
    import Cardinal
    import Census
    import Census_SQL
    import Census_Store
    import Census_Test_Support
    import Git
    import ISO_9075_Call_Level_Interface
    import GitHub
    import Package
    import Package_Manager_Model
    import Path
    import SQL
    import SQL_Macros
    import SQLite
    import Tagged
    import Testing
    import Text
    import Time
    import Version

    @Suite(.timeLimit(.minutes(1))) struct `Census.Store Tests` {
        @Test func `the store and its rules keep their laws on SQLite`() async throws {
            let violations = try await Census.Laws.violations(of: try SQLite.Database())
            #expect(violations == [])
        }

        @Test func `the removal of superseded results keeps what the loop it replaced kept, on SQLite`() async throws {
            #expect(try await Census.Laws.retaining(on: try SQLite.Database()) == [])
        }

        @Test func `the store keeps the laws of a sweep's plan on SQLite`() async throws {
            #expect(try await Census.Laws.plans(on: try SQLite.Database()) == [])
        }

        @Test func `a repository renamed after it was stated is stated under its new name and keeps one row, on SQLite`() async throws {
            let violations = try await Census.Laws.renames(on: try SQLite.Database())
            #expect(violations == [])
        }

        @Test func `a repository that leaves the inventory leaves its lint counts, on SQLite`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            let kept = GitHub.Repository.Slug(owner: "invented", name: "Kept")
            let moved = GitHub.Repository.Slug(owner: "invented", name: "moved")
            let placed = [kept, moved].map { Census.Placement(repository: $0, visibility: .public, archived: false) }
            _ = try await store.place(.init(owners: ["invented"], placements: placed, at: .init(secondsSinceUnixEpoch: 1)))
            let lint: [(Census.Repository.ID, Git.Object.ID, Census.Lint.Tool, Cardinal)] = ["invented/kept", "invented/moved"].map {
                (Census.Repository.ID($0), .invented(1), .swiftLinter, 3)
            }
            _ = try await store.record(.invented(.linux, at: 10, checks: [], lint: lint))
            #expect(try await store.lint().map(\.repository.underlying).sorted() == ["invented/kept", "invented/moved"])
            _ = try await store.place(.init(owners: ["invented"], placements: [placed[0]], at: .init(secondsSinceUnixEpoch: 20)))
            #expect(try await store.lint().map(\.repository.underlying) == ["invented/kept"])
        }

        @Test func `a list of sweeps sums each sweep's runner and wait seconds, as the sweep read alone does`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            func at(_ seconds: Int64) -> Time.Instant { .init(secondsSinceUnixEpoch: seconds) }
            let jobs: [Census.Sweep.Job] = [
                .init(name: "a", queued: at(100), started: at(130), completed: at(730), conclusion: "success"),
                .init(name: "b", queued: at(100), started: at(160), completed: at(460), conclusion: "success"),
                .init(name: "c", conclusion: "cancelled"),
            ]
            let timed = Census.Sweep.invented(.linux, at: 1_000, checks: [])
            _ = try await store.record(
                Census.Sweep(kind: timed.kind, run: timed.run, at: timed.at, jobs: jobs, results: [], lint: [])
            )
            let untimed = Census.Sweep.invented(.linux, at: 2_000, checks: [])
            _ = try await store.record(
                Census.Sweep(kind: untimed.kind, run: untimed.run, at: untimed.at, jobs: [jobs[2]], results: [], lint: [])
            )
            _ = try await store.record(Census.Sweep.invented(.linux, at: 3_000, checks: []))
            let listed = try await store.sweeps(limit: 5)
            #expect(listed.map(\.ran) == [nil, 0, 900])
            #expect(listed.map(\.waited) == [nil, 0, 90])
            let alone = try await store.sweeps(sweep: listed[2].id)
            #expect(alone.map(\.ran) == [900] && alone.map(\.waited) == [90])
            #expect(alone.first?.jobs.count == 3)
            #expect(try await store.sweeps(limit: 1).map(\.id) == [listed[0].id])
        }

        @Test func `an excepted check passes only with an exception whose issue is open, on SQLite`() async throws {
            #expect(try await Census.Laws.exceptions(on: try SQLite.Database()) == [])
        }

        @Test func `a head is a candidate from the verdicts of an older head, and a check is asked of a head once`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            _ = try await store.ingest(Census.Run.Reading.sound)
            let (repository, read) = try #require(try await store.heads().min { $0.key.underlying < $1.key.underlying })
            let head = try #require(Git.Object.ID(rawValue: read))
            let older = Git.Object.ID.invented(77)
            let gates = Census.Check.Kind.allCases.filter(\.isGate)
            for (index, kind) in gates.enumerated() {
                let state: Census.Check.State = kind == .macos ? .notrun : .green
                var checks = [(repository, older, Census.Check.State.green)]
                if kind == .linux || kind == .macos { checks.append((repository, head, state)) }
                _ = try await store.record(
                    .invented(kind, at: 100 + Int64(index), checks: checks, lint: Census.Lint.Tool.allCases.map { (repository, head, $0, 0) })
                )
            }
            let candidacy = try #require(try await store.candidacy(of: [repository, "invented/nowhere"]).first)
            #expect(candidacy.refused == [])
            #expect(candidacy.stale == gates.filter { $0 != .linux })
            #expect(try await store.candidacy(of: ["invented/nowhere"]).first?.refused == ["no head read"])
            let asked = Census.Check.Request(repository: repository, head: head, kind: .macos, at: .init(secondsSinceUnixEpoch: 200))
            #expect(try await store.request([asked, asked]) == 1)
            #expect(try await store.request([asked]) == 0)
            #expect(try await store.requests() == [asked])
        }

        @Test func `a head's candidacy reads only the newest verdict of an older head on each kind`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            _ = try await store.ingest(Census.Run.Reading.sound)
            let (repository, _) = try #require(try await store.heads().min { $0.key.underlying < $1.key.underlying })
            _ = try await store.record(.invented(.linux, at: 100, checks: [(repository, .invented(77), .green)]))
            _ = try await store.record(.invented(.linux, at: 200, checks: [(repository, .invented(78), .red)]))
            let verdicts = try await store.database.read { connection throws(ISO.`9075`.Error) -> [Census.Check.Record] in
                try Census.Check.Record.verdicts(of: [repository.underlying.lowercased()]).fetch.all(connection)
            }
            #expect(verdicts.map(\.head) == [Git.Object.ID.invented(78).rawValue])
            let candidacy = try #require(try await store.candidacy(of: [repository]).first)
            #expect(candidacy.refused.contains("linux: red at an older head"))
        }

        @Test func `the organization of a repository and a fork's proof and differences are kept`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            let fork = GitHub.Repository.Slug(owner: "invented-forks", name: "outside-alpha")
            let stated = Census.Repository.Statement(
                class: .fork,
                upstream: "https://github.com/outside/alpha",
                matches: "1.0.0",
                organization: "invented-forks",
                proof: .init(tests: 12, passing: 11),
                differences: ["`first` does not exist, by its reason.", "The floor is Swift 6.4."]
            )
            let placed = Census.Placement(repository: fork, visibility: .public, archived: false)
            #expect(try await store.state([(fork, stated)], placing: [placed], at: .init(secondsSinceUnixEpoch: 1)) == .success(1))
            let held = try await store.placements()
            #expect(held.map(\.statement) == [stated])
            let none = Census.Repository.Statement(class: .fork, differences: [])
            #expect(try await store.state([(fork, none)], at: .init(secondsSinceUnixEpoch: 3)) == .success(1))
            #expect(try await store.placements().map(\.statement) == [none])
        }

        @Test func `a platform package keeps its layer, and only a change that names the layer as none makes it none`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            let posix = GitHub.Repository.Slug(owner: "invented", name: "posix")
            let stated = Census.Repository.Statement(class: .composition, organization: "invented", layer: .retry)
            let placed = Census.Placement(repository: posix, visibility: .public, archived: false)
            #expect(try await store.state([(posix, stated)], placing: [placed], at: .init(secondsSinceUnixEpoch: 1)) == .success(1))
            #expect(try await store.placements().map(\.statement.layer) == [.retry])
            let classing = Census.Repository.Statement.Change(.init(class: .composition), naming: [.class])
            #expect(try await store.state([(posix, classing)], at: .init(secondsSinceUnixEpoch: 2)) == .success(1))
            #expect(try await store.placements().map(\.statement.layer) == [.retry])
            let clearing = Census.Repository.Statement.Change(.init(), naming: [.layer])
            #expect(try await store.state([(posix, clearing)], at: .init(secondsSinceUnixEpoch: 3)) == .success(1))
            #expect(try await store.placements().map(\.statement) == [.init(class: .composition, organization: "invented")])
        }

        @Test func `a change that names only platforms keeps the class that was stated`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            let alpha = GitHub.Repository.Slug(owner: "invented", name: "alpha")
            let placed = Census.Placement(repository: alpha, visibility: .public, archived: false)
            let classing = Census.Repository.Statement.Change(.init(class: .atom), naming: [.class])
            #expect(try await store.state([(alpha, classing)], placing: [placed], at: .init(secondsSinceUnixEpoch: 1)) == .success(1))
            let platforms = Census.Repository.Statement.Change(.init(platforms: ["linux"]), naming: [.platforms])
            #expect(try await store.state([(alpha, platforms)], at: .init(secondsSinceUnixEpoch: 2)) == .success(1))
            #expect(try await store.placements().map(\.statement) == [.init(class: .atom, platforms: ["linux"])])
        }

        @Test func `a change that names the class with no value clears it and keeps the rest`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            let alpha = GitHub.Repository.Slug(owner: "invented", name: "alpha")
            let placed = Census.Placement(repository: alpha, visibility: .public, archived: false)
            let stated = Census.Repository.Statement(class: .atom, platforms: ["linux"])
            #expect(try await store.state([(alpha, stated)], placing: [placed], at: .init(secondsSinceUnixEpoch: 1)) == .success(1))
            let clearing = Census.Repository.Statement.Change(.init(), naming: [.class])
            #expect(try await store.state([(alpha, clearing)], at: .init(secondsSinceUnixEpoch: 2)) == .success(1))
            #expect(try await store.placements().map(\.statement) == [.init(platforms: ["linux"])])
        }

        @Test func `a listing keeps what the inventory states, and only a complete one removes a repository`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            let alpha = GitHub.Repository.Slug(owner: "invented", name: "alpha")
            let beta = GitHub.Repository.Slug(owner: "invented", name: "beta")
            let stated = Census.Repository.Statement(class: .atom, readme: "E", platforms: ["apple", "linux"], embeddedTarget: "Alpha")
            let placed = Census.Placement(repository: alpha, visibility: .public, archived: false, description: "First description.")
            #expect(try await store.state([(alpha, stated)], at: .init(secondsSinceUnixEpoch: 1)) == .failure(.init(unplaced: ["invented/alpha"])))
            #expect(try await store.state([(alpha, stated)], placing: [placed], at: .init(secondsSinceUnixEpoch: 1)) == .success(1))
            let archived = Census.Placement(repository: alpha, visibility: .public, archived: true, description: "Updated description.")
            let hidden = Census.Placement(repository: beta, visibility: .private, archived: false)
            _ = try await store.place(.init(owners: ["invented"], placements: [archived, hidden], at: .init(secondsSinceUnixEpoch: 2)))
            #expect(try await store.placements() == [.init(repository: alpha, visibility: .public, archived: true, description: "Updated description.", statement: stated), hidden])
            _ = try await store.place(.init(owners: ["invented"], placements: [archived], at: .init(secondsSinceUnixEpoch: 3), complete: false))
            #expect(try await store.placements().map(\.repository) == [alpha, beta])
            _ = try await store.place(.init(owners: ["invented"], placements: [hidden], at: .init(secondsSinceUnixEpoch: 4)))
            #expect(try await store.placements() == [hidden])
            let moved = Census.Placement(repository: .init(owner: "elsewhere", name: "beta"), visibility: .private, archived: true)
            _ = try await store.state([(beta, .init(class: .product))], at: .init(secondsSinceUnixEpoch: 5))
            _ = try await store.place(.init(owners: ["invented", "elsewhere"], placements: [moved], at: .init(secondsSinceUnixEpoch: 6)))
            #expect(try await store.placements().map(\.statement) == [.init(class: .product)])
        }

        @Test func `a revision takes its class from the inventory when it is stored, and again when the inventory changes`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            var reading = Census.Run.Reading.sound
            for index in reading.revisions.indices { reading.revisions[index].class = nil }
            let first = try #require(reading.revisions.first).revision.repository.id
            let slug = try #require(GitHub.Repository.Slug(first.underlying))
            let placed = Census.Placement(repository: slug, visibility: .public, archived: false)
            _ = try await store.state([(slug, .init(class: .composition))], placing: [placed], at: .init(secondsSinceUnixEpoch: 1))
            _ = try await store.ingest(reading)
            func stored() async throws -> [Swift.String?] {
                try await database.read { connection in
                    try #sql(
                        """
                        SELECT "class" FROM "repositoryRevisions" WHERE "repository" = \(bind: first.underlying)
                        """,
                        as: Swift.String?.self
                    )
                    .fetch.all(connection)
                }
            }
            #expect(try await stored() == ["composition"])
            _ = try await store.state([(slug, .init(class: .atom))], at: .init(secondsSinceUnixEpoch: 2))
            #expect(try await stored() == ["atom"])
            _ = try await store.state([(slug, .init())], at: .init(secondsSinceUnixEpoch: 3))
            #expect(try await stored() == [nil])
        }

        @Test func `two revisions of one repository in a reading are both stored`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            let reading = Census.Run.Reading(
                name: "both",
                at: .init(secondsSinceUnixEpoch: 0),
                revisions: [Census.Run.Reading.sound.revisions[0], Census.Run.Reading.unsound.revisions[0]]
            )
            #expect(try await store.ingest(reading) == .init(run: 1, stored: 2, known: 0))
            #expect(try await store.ingest(reading) == .init(run: 2, stored: 0, known: 2))
            #expect(try await store.runs() == [.init(id: 1, name: "both", at: .init(secondsSinceUnixEpoch: 0)), .init(id: 2, name: "both", at: .init(secondsSinceUnixEpoch: 0))])
        }

        @Test func `a list is stored as a JSON array, which keeps a comma or a newline its items hold`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            var reading = Census.Run.Reading.sound
            reading.revisions[0].products.append(
                .init(package: "invented/swift-alpha", name: "Listed", targets: ["Alpha, Beta", "Gamma\nDelta"])
            )
            _ = try await store.ingest(reading)
            let rows = try await database.read { connection in
                try Census.Product.Record.where { $0.name.eq("Listed") }.fetch.all(connection)
            }
            #expect(rows.map(\.targets) == [#"["Alpha, Beta","Gamma\nDelta"]"#])
        }

        @Test func `of a revision's sources the store keeps its public declarations and each target's public members`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            var reading = Census.Run.Reading.sound
            var facts = reading.revisions[0]
            let target = try #require(facts.targets.first)
            facts.declarations.append(
                .init(package: target.package, target: target.name, path: "Hidden", access: .internal, file: "Sources/Hidden.swift")
            )
            for access in [Census.Access.public, .public, .internal] {
                facts.members.append(
                    .init(package: target.package, target: target.name, owner: "Alpha", name: "member", access: access, file: "Sources/Alpha.swift")
                )
            }
            reading.revisions[0] = facts
            _ = try await store.ingest(reading)
            let (paths, counts) = try await database.read { connection in
                (
                    try Census.Declaration.Record
                        .where { $0.package.eq(target.package.underlying) && $0.target.eq(target.name.underlying) }
                        .fetch.all(connection).map(\.path),
                    try Census.Target.Record
                        .where { $0.package.eq(target.package.underlying) && $0.name.eq(target.name.underlying) }
                        .fetch.all(connection).map(\.members)
                )
            }
            let mine = { (package: Census.Package.ID, name: Package.Target.Name) in package == target.package && name == target.name }
            let declared = facts.declarations.filter { mine($0.package, $0.target) && $0.access == .public }
            #expect(paths.sorted() == declared.map(\.path.description).sorted())
            #expect(!paths.contains("Hidden"))
            #expect(counts == [facts.members.filter { mine($0.package, $0.target) && $0.access == .public }.count])
        }

        @Test func `a revision read by another reader version is read again`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            let sound = Census.Run.Reading.sound
            let count = Cardinal(UInt(sound.revisions.count))
            #expect(try await store.ingest(sound) == .init(run: 1, stored: count, known: 0))
            try await database.write { connection in
                try #sql(#"UPDATE "repositoryRevisions" SET "reader" = "reader" - 1"#, as: Void.self).execute(connection)
            }
            #expect(try await store.ingest(sound) == .init(run: 2, stored: count, known: 0))
            #expect(try await store.ingest(sound) == .init(run: 3, stored: 0, known: count))
        }
    }
#endif
