#if Reader && Store && Rules
    import Async_Fanout
    import Census
    import File_System
    import File_System_Test_Support
    import Git
    import GitHub
    import JSON
    import Path
    import Tagged
    import Testing

    @testable import Census_Reader

    @Suite(.timeLimit(.minutes(1))) struct `Census.Reader.Cache Tests` {
        typealias Fleet = `Census.Reader Tests`

        @Test func `a roster is its names, each once, without empty lines and comments`() throws {
            let roster = try Census.Reader.Roster(lines: "# invented\ninvented/swift-alpha\n\n  invented/swift-beta  \ninvented/swift-alpha\n")
            #expect(roster.repositories == [.init(owner: "invented", name: "swift-alpha"), .init(owner: "invented", name: "swift-beta")])
            #expect(try (roster + Census.Reader.Roster(names: ["invented/swift-beta", "invented/gamma"])).repositories.count == 3)
            #expect(throws: Census.Reader.Error.roster("no-owner")) { try Census.Reader.Roster(names: ["no-owner"]) }
        }

        @Test func `a local mirror stands for the repository its last two segments name, and no other host does`() {
            #expect(GitHub.Repository.Slug(mirror: "file:///invented/remotes/invented/swift-alpha.git") == .init(owner: "invented", name: "swift-alpha"))
            #expect(GitHub.Repository.Slug(mirror: "/invented/remotes/invented/swift-alpha/") == .init(owner: "invented", name: "swift-alpha"))
            #expect(GitHub.Repository.Slug(mirror: #"file://D:\invented\remotes/invented/swift-alpha.git"#) == .init(owner: "invented", name: "swift-alpha"))
            #expect(GitHub.Repository.Slug(mirror: #"D:\invented\remotes\invented\swift-alpha\"#) == .init(owner: "invented", name: "swift-alpha"))
            #expect(GitHub.Repository.Slug(mirror: "https://invented.example/invented/swift-alpha.git") == nil)
            #expect(GitHub.Repository.Slug(mirror: "/swift-alpha.git") == nil)
            #expect(GitHub.Repository.Slug(origin: "https://invented.example/invented/swift-alpha.git") == nil)
            #expect(GitHub.Repository.Slug(origin: "git@github.com:invented/swift-alpha.git") == .init(owner: "invented", name: "swift-alpha"))
        }

        @Test func `a clone is made shallow at the remote's head, left when nothing moved, and fast-forwarded when it did`() async throws {
            try await File.Directory.temporary { scratch in
                let remotes = File.Directory(try Fleet.path("\(scratch.path.string)/remotes"))
                let slug: GitHub.Repository.Slug = .init(owner: "invented", name: "swift-alpha")
                _ = try Fleet.repository(slug, holding: [("alpha.txt", "one\n")], under: remotes, suffix: ".git")
                let remote = try Fleet.path("\(remotes.path.string)/\(slug).git")
                let git = Git.Client()
                try File(try Fleet.path("\(remote.string)/alpha.txt")).write.atomic("two\n")
                try git.add(["alpha.txt"], at: remote)
                let first = try git.commit(message: "invented", at: remote)

                let cache = Census.Reader.Cache(
                    directory: try Fleet.path("\(scratch.path.string)/cache"),
                    remote: "file://\(remotes.path.string)/"
                )
                let roster = Census.Reader.Roster([slug])
                let fanout = Async.Fanout(jobs: 2)
                #expect(try await cache.fetch(roster, fanout: fanout) == [.init(repository: slug, head: first, change: .cloned)])
                let clone = try Fleet.path("\(cache.directory.string)/\(slug)")
                #expect(try git.count(of: "HEAD", at: clone) == 1)
                #expect(try git.status(at: clone).isEmpty)
                #expect(GitHub.Repository.Slug(origin: try git.remote("origin", at: clone)) == slug)
                #expect(try await cache.fetch(roster, fanout: fanout) == [.init(repository: slug, head: first, change: .unchanged)])

                try File(try Fleet.path("\(remote.string)/alpha.txt")).write.atomic("three\n")
                try git.add(["alpha.txt"], at: remote)
                let second = try git.commit(message: "invented", at: remote)
                let forwarded = try await cache.fetch(roster, fanout: fanout)
                #expect(forwarded == [.init(repository: slug, head: second, change: .forwarded)])
                #expect(try git.head(at: clone) == second)
                #expect(try git.status(at: clone).isEmpty)
                #expect(forwarded.map { JSON($0).serialize() } == [#"{"repository":"invented/swift-alpha","head":"\#(second.rawValue)","change":"forwarded"}"#])
            }
        }

        @Test func `a repository that cannot be fetched fails the fetch and is named, after the others were fetched`() async throws {
            try await File.Directory.temporary { scratch in
                let remotes = File.Directory(try Fleet.path("\(scratch.path.string)/remotes"))
                let head = try Fleet.repository(.init(owner: "invented", name: "swift-alpha"), holding: [("alpha.txt", "one\n")], under: remotes, suffix: ".git")
                let cache = Census.Reader.Cache(
                    directory: try Fleet.path("\(scratch.path.string)/cache"),
                    remote: "file://\(remotes.path.string)/"
                )
                let roster = try Census.Reader.Roster(names: ["invented/missing", "invented/swift-alpha"])
                do {
                    _ = try await cache.fetch(roster, fanout: .init(jobs: 2))
                    Issue.record("a missing remote was fetched")
                } catch let error as Census.Reader.Error {
                    guard case .unfetched(let reasons) = error else {
                        Issue.record("\(error)")
                        return
                    }
                    #expect(reasons.count == 1)
                    #expect(reasons.first?.hasPrefix("invented/missing: git clone failed") == true)
                }
                #expect(try Git.Client().head(at: try Fleet.path("\(cache.directory.string)/invented/swift-alpha")) == head)
                #expect(cache.strays(beyond: Census.Reader.Roster([.init(owner: "invented", name: "missing")])) == ["invented/swift-alpha"])
                #expect(cache.strays(beyond: roster) == [])
            }
        }
    }
#endif
