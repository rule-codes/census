import Census
import Census_Inventory
import Census_Server
import GitHub
import JSON
import Process
import Tagged
import Testing
import Time

@Suite struct `Census.Server.CLI.Latest Tests` {
    @Test func `the forks with an upstream are listed with their latest, each with all that is stated of it, and none is removed`() throws {
        let document = try JSON.parse(
            """
            {"owners":["stack-forks","stack"],"placement":[
            {"repository":"stack-forks/swift-tagged","owner":"stack-forks","visibility":"public","archived":false,"class":"fork",
            "description":"A tagged value.","readme":"E","upstream":"https://github.com/outside/swift-tagged","matches":"1.0.0"},
            {"repository":"stack-forks/old","owner":"stack-forks","visibility":"public","archived":true,"class":"fork","upstream":"outside/old"},
            {"repository":"stack-forks/bare","owner":"stack-forks","visibility":"public","archived":false,"class":"fork"},
            {"repository":"stack/alpha","owner":"stack","visibility":"public","archived":false,"class":"atom"}]}
            """
        )
        let forks = Census.Server.CLI.Latest.forks(try Census.Server.Placement.held(document, from: "invented"))
        #expect(forks.map(\.fork.repository.description) == ["stack-forks/swift-tagged"])
        #expect(forks.map(\.upstream) == ["https://github.com/outside/swift-tagged"])
        let stated = Census.Server.CLI.Latest.stating("1.1.0", of: forks[0].fork)
        let listing = try #require(Census.Server.CLI.Latest.listing([stated], at: .init(secondsSinceUnixEpoch: 7)))
        let read = try Census.Placement.Listing(parsing: Array(JSON(listing).serialize().utf8))
        #expect(!read.complete)
        #expect(read.owners.map(\.underlying) == ["stack-forks"])
        #expect(read.placements.map(\.description) == ["A tagged value."])
        #expect(
            read.placements.map(\.statement) == [
                .init(class: .fork, readme: "E", upstream: "https://github.com/outside/swift-tagged", matches: "1.0.0", latest: "1.1.0")
            ]
        )
        #expect(Census.Server.CLI.Latest.listing([], at: .init(secondsSinceUnixEpoch: 7)) == nil)
    }

    @Test func `an upstream is read at its address, and at GitHub when it is an owner and a name`() {
        #expect(Census.Server.CLI.Latest.remote("https://github.com/outside/swift-tagged") == "https://github.com/outside/swift-tagged")
        #expect(Census.Server.CLI.Latest.remote("outside/swift-tagged") == "https://github.com/outside/swift-tagged")
    }

    @Test func `a tag of the fork on the upstream's history is tagged, an annotated tag by its peeled commit`() throws {
        let upstream = Swift.String(repeating: "a", count: 40)
        let own = Swift.String(repeating: "b", count: 40)
        let annotation = Swift.String(repeating: "c", count: 40)
        let advertised = """
            \(own)\trefs/tags/2.0.0
            \(annotation)\trefs/tags/1.17.2
            \(upstream)\trefs/tags/1.17.2^{}
            \(upstream)\trefs/tags/1.0.0

            """
        #expect(
            try Census.Server.CLI.Latest.tagged(Array(advertised.utf8), history: [upstream, annotation])
                == ["1.0.0 \(upstream)", "1.17.2 \(upstream)"]
        )
        #expect(try Census.Server.CLI.Latest.tagged(Array(advertised.utf8), history: [own]) == ["2.0.0 \(own)"])
        #expect(try Census.Server.CLI.Latest.tagged([], history: [upstream]) == [])
    }

    @Test func `the tags of a fork are read against its upstream's history`() throws {
        let root = try Self.run("mktemp", ["-d"]).filter { !$0.isNewline }
        let upstream = "\(root)/upstream"
        let fork = "\(root)/fork"
        let first = try Self.commit("upstream one", in: Self.make(upstream))
        try Self.run("git", ["-C", upstream, "tag", "1.0.0"])
        _ = try Self.commit("upstream two", in: upstream)
        let own = try Self.commit("fork one", in: Self.make(fork))
        try Self.run("git", ["-C", fork, "tag", "-a", "-m", "own", "2.0.0"])
        #expect(try Census.Server.CLI.Latest.tagged(fork: fork, upstream: upstream) == [])
        try Self.run("git", ["-C", fork, "fetch", "--quiet", "--no-tags", upstream, "main:upstream"])
        try Self.run("git", ["-C", fork, "tag", "-a", "-m", "kept", "1.0.0", first])
        #expect(try Census.Server.CLI.Latest.tagged(fork: fork, upstream: upstream) == ["1.0.0 \(first)"])
        #expect(!own.isEmpty)
        try Self.run("rm", ["-rf", root])
    }

    @discardableResult
    static func run(_ executable: Swift.String, _ arguments: [Swift.String]) throws -> Swift.String {
        let output = try Process.Spawn.run(.init(executable: "/usr/bin/env", arguments: [executable] + arguments, stdout: .pipe, stderr: .pipe))
        guard output.status == .exited(code: 0) else {
            throw Census.Server.Error.configuration(Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self))
        }
        return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
    }

    static func make(_ repository: Swift.String) throws -> Swift.String {
        try run("git", ["init", "--quiet", "-b", "main", repository])
        try run("git", ["-C", repository, "config", "user.name", "fixture"])
        try run("git", ["-C", repository, "config", "user.email", "fixture@example.com"])
        return repository
    }

    static func commit(_ message: Swift.String, in repository: Swift.String) throws -> Swift.String {
        try run("git", ["-C", repository, "commit", "--quiet", "--allow-empty", "-m", message])
        return try run("git", ["-C", repository, "rev-parse", "HEAD"]).filter { !$0.isNewline }
    }
}
