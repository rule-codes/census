import Census
import Census_Inventory
import Census_Server
import GitHub
import JSON
import Tagged
import Testing
import Time

@Suite struct `Census.Server.CLI.Latest Tests` {
    @Test func `the forks with an upstream are listed with their latest, each with all that is stated of it, and none is removed`() throws {
        let document = try JSON.parse(
            """
            {"owners":["rule-forks","rule-codes"],"placement":[
            {"repository":"rule-forks/swift-tagged","owner":"rule-forks","visibility":"public","archived":false,"class":"fork",
            "description":"A tagged value.","readme":"E","upstream":"https://github.com/outside/swift-tagged","matches":"1.0.0"},
            {"repository":"rule-forks/old","owner":"rule-forks","visibility":"public","archived":true,"class":"fork","upstream":"outside/old"},
            {"repository":"rule-forks/bare","owner":"rule-forks","visibility":"public","archived":false,"class":"fork"},
            {"repository":"rule-codes/alpha","owner":"rule-codes","visibility":"public","archived":false,"class":"atom"}]}
            """
        )
        let forks = Census.Server.CLI.Latest.forks(try Census.Server.Placement.held(document, from: "invented"))
        #expect(forks.map(\.fork.repository.description) == ["rule-forks/swift-tagged"])
        #expect(forks.map(\.upstream) == ["https://github.com/outside/swift-tagged"])
        let stated = Census.Server.CLI.Latest.stating("1.1.0", of: forks[0].fork)
        let listing = try #require(Census.Server.CLI.Latest.listing([stated], at: .init(secondsSinceUnixEpoch: 7)))
        let read = try Census.Placement.Listing(parsing: Array(JSON(listing).serialize().utf8))
        #expect(!read.complete)
        #expect(read.owners.map(\.underlying) == ["rule-forks"])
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
}
