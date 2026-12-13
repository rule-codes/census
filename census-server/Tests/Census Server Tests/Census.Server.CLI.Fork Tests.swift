import Cardinal
import Census
import Census_Inventory
import Census_Server
import GitHub
import JSON
import Tagged
import Testing
import Time

@Suite struct `Census.Server.CLI.Fork Tests` {
    @Test func `a fork is stated with the counts of its test run and the differences of its README, and what else is stated stays`() throws {
        let document = try JSON.parse(
            """
            {"owners":["rule-forks","rule-codes"],"placement":[
            {"repository":"rule-forks/outside-alpha","owner":"rule-forks","visibility":"public","archived":false,"class":"fork",
            "upstream":"https://github.com/outside/alpha","matches":"1.0.0","organization":"rule-forks","differences":["An old one."]},
            {"repository":"rule-codes/alpha","owner":"rule-codes","visibility":"public","archived":false,"class":"atom"}]}
            """
        )
        let held = try Census.Server.Placement.held(document, from: "invented")
        #expect(Census.Server.CLI.Fork.fork("rule-codes/alpha", among: held) == nil)
        let fork = try #require(Census.Server.CLI.Fork.fork("Rule-Forks/Outside-Alpha", among: held))
        let readme = "# outside-alpha\n\n## What differs from the upstream\n\n- `first` does not exist.\n"
        let stated = Census.Server.CLI.Fork.stating(tests: 12, passing: 11, readme: readme, of: fork)
        #expect(
            stated.statement
                == .init(
                    class: .fork,
                    upstream: "https://github.com/outside/alpha",
                    matches: "1.0.0",
                    organization: "rule-forks",
                    proof: .init(tests: 12, passing: 11),
                    differences: ["`first` does not exist."]
                )
        )
        let kept = Census.Server.CLI.Fork.stating(tests: -1, passing: -1, readme: "# outside-alpha\n", of: stated)
        #expect(kept.statement == stated.statement)
    }
}
