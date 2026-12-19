import Census
import Census_Server
import GitHub
import JSON
import Testing

@Suite struct `Census.Server.CLI.Settings Tests` {
    let sha = "0123456789abcdef0123456789abcdef01234567"

    @Test func `the settings are green only when main and the tags are protected and both features are on`() {
        let rules = [GitHub.Ruleset.Rule(type: "deletion", ruleset: 1), GitHub.Ruleset.Rule(type: "non_fast_forward", ruleset: 1)]
        let rulesets = [
            GitHub.Ruleset(id: 1, name: "main", target: "branch", enforcement: "active"),
            GitHub.Ruleset(id: 2, name: "tags", target: "tag", enforcement: "evaluate"),
        ]
        let settings = Census.Server.Settings(
            rules: rules,
            rulesets: rulesets,
            reporting: .init(isEnabled: true),
            security: .init(isScanning: false),
            description: "A package."
        )
        #expect(settings == .init(main: true, tags: false, reporting: true, scanning: false))
        let line = settings.line(name: "a", sha: sha)
        #expect(String(line["state"]) == "red")
        #expect(String(line["detail"]) == "tags are not protected, secret scanning is off")
        let whole = Census.Server.Settings(main: true, tags: true, reporting: true, scanning: true).line(name: "a", sha: sha)
        #expect(String(whole["state"]) == "green")
        #expect(!Census.Server.Settings(rules: [], rulesets: rulesets, reporting: .init(isEnabled: true), security: nil).main)
    }

    @Test func `secret scanning GitHub does not tell of is not known, and not red`() {
        let rules = [GitHub.Ruleset.Rule(type: "deletion", ruleset: 1), GitHub.Ruleset.Rule(type: "non_fast_forward", ruleset: 1)]
        let rulesets = [GitHub.Ruleset(id: 2, name: "tags", target: "tag", enforcement: "active")]
        let settings = Census.Server.Settings(rules: rules, rulesets: rulesets, reporting: .init(isEnabled: true), security: nil, description: "A package.")
        #expect(settings.scanning == nil)
        let line = settings.line(name: "a", sha: sha)
        #expect(String(line["state"]) != "red")
        #expect(!String(line["detail"]).contains("secret scanning is off"))
        #expect(String(line["detail"]).contains("secret scanning is not known"))
    }

    @Test func `each repository of heads.json is read at the owner its line names`() {
        let document: JSON = .array([
            .object([("name", .string("stripe")), ("owner", .string("rule-interfaces")), ("sha", .string(sha))]),
            .object([("name", .string("json")), ("sha", .string(sha))]),
        ])
        let heads = Census.Server.CLI.Settings.heads(owner: "rule-codes", document)
        #expect(heads["stripe"]?.repository == "rule-interfaces/stripe")
        #expect(heads["stripe"]?.sha == sha)
        #expect(heads["json"]?.repository == "rule-codes/json")
    }

    @Test func `a repository with no description is red`() {
        let rules = [GitHub.Ruleset.Rule(type: "deletion", ruleset: 1), GitHub.Ruleset.Rule(type: "non_fast_forward", ruleset: 1)]
        let rulesets = [GitHub.Ruleset(id: 2, name: "tags", target: "tag", enforcement: "active")]
        for description in [nil, "", "  "] as [String?] {
            let settings = Census.Server.Settings(
                rules: rules, rulesets: rulesets, reporting: .init(isEnabled: true), security: .init(isScanning: true), description: description
            )
            let line = settings.line(name: "a", sha: sha)
            #expect(String(line["state"]) == "red")
            #expect(String(line["detail"]) == "the repository has no description")
        }
        let described = Census.Server.Settings(
            rules: rules, rulesets: rulesets, reporting: .init(isEnabled: true), security: .init(isScanning: true), description: "A package."
        )
        #expect(String(described.line(name: "a", sha: sha)["state"]) == "green")
    }

    @Test func `a repository GitHub did not answer about is not run`() {
        let line = Census.Server.Settings.notrun(name: "a", sha: sha, detail: "GitHub did not answer")
        #expect(String(line["state"]) == "notrun")
        #expect(String(line["sha"]) == sha)
    }

    @Test func `a slice holds every n-th name of the sorted list, and the slices hold every name once`() {
        let names = ["e", "a", "d", "b", "c"]
        #expect(Census.Server.Settings.slice(names, number: 1, of: 2) == ["b", "d"])
        #expect(Census.Server.Settings.slice(names, number: 26, of: 2) == ["a", "c", "e"])
        #expect(Census.Server.Settings.slice(names, number: 7, of: 1) == ["a", "b", "c", "d", "e"])
    }
}
