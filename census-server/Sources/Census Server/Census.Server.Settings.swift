public import Census
public import GitHub
public import JSON

extension Census.Server {
    /// What GitHub says of four settings of a repository: whether `main` and the tags are protected, and whether
    /// private vulnerability reporting and secret scanning are on. `scanning` is nil when GitHub did not say: it tells
    /// a token without admin rights nothing of a repository's security and analysis.
    public struct Settings: Swift.Sendable, Swift.Equatable {
        public var main: Swift.Bool
        public var tags: Swift.Bool
        public var reporting: Swift.Bool
        public var scanning: Swift.Bool?

        public init(main: Swift.Bool, tags: Swift.Bool, reporting: Swift.Bool, scanning: Swift.Bool?) {
            self.main = main
            self.tags = tags
            self.reporting = reporting
            self.scanning = scanning
        }
    }
}

extension Census.Server.Settings {
    /// The settings in GitHub's answers: `main` is protected when its rules forbid deletion and a push that is no
    /// fast-forward, and the tags when an active ruleset targets them. Secret scanning is not known when the answer
    /// holds no security and analysis.
    public init(
        rules: [GitHub.Ruleset.Rule],
        rulesets: [GitHub.Ruleset],
        reporting: GitHub.Repository.Reporting,
        security: GitHub.Repository.Security?
    ) {
        let types = Swift.Set(rules.map(\.type))
        self.init(
            main: types.contains("deletion") && types.contains("non_fast_forward"),
            tags: rulesets.contains { $0.target == "tag" && $0.enforcement == "active" },
            reporting: reporting.isEnabled,
            scanning: security?.isScanning
        )
    }

    /// What is not set, in words; nothing when all four are, or when secret scanning is not known and the other three
    /// are.
    public var missing: [Swift.String] {
        var missing: [Swift.String] = []
        if !main { missing.append("main is not protected") }
        if !tags { missing.append("tags are not protected") }
        if !reporting { missing.append("private vulnerability reporting is off") }
        if scanning == false { missing.append("secret scanning is off") }
        return missing
    }

    /// The line of the check settings for the repository `name` at `sha`: green when all that is known is set, red
    /// with what is not. When secret scanning is not known, the detail says so and its field is null.
    public func line(name: Swift.String, sha: Swift.String) -> JSON {
        let missing = self.missing
        var detail: [Swift.String]
        if !missing.isEmpty {
            detail = missing
        } else if scanning == nil {
            detail = ["main and tags protected, private vulnerability reporting on"]
        } else {
            detail = ["main and tags protected, private vulnerability reporting and secret scanning on"]
        }
        if scanning == nil { detail.append("secret scanning is not known") }
        return .object([
            ("name", .string(name)), ("sha", .string(sha)), ("state", .string(missing.isEmpty ? "green" : "red")),
            ("detail", .string(detail.joined(separator: ", "))),
            ("main", .bool(main)), ("tags", .bool(tags)), ("reporting", .bool(reporting)), ("scanning", scanning.map(JSON.bool) ?? .null),
        ])
    }

    /// The line of a repository GitHub did not answer about: the check did not run.
    public static func notrun(name: Swift.String, sha: Swift.String, detail: Swift.String) -> JSON {
        .object([("name", .string(name)), ("sha", .string(sha)), ("state", .string("notrun")), ("detail", .string(Swift.String(detail.prefix(300))))])
    }

    /// Slice `slice` of `names`, sorted and read in `slices` slices: every `slices`-th name, so that the slices
    /// together hold each name once.
    public static func slice(_ names: [Swift.String], number slice: Swift.Int, of slices: Swift.Int) -> [Swift.String] {
        guard slices > 1 else { return names.sorted() }
        let start = ((slice % slices) + slices) % slices
        return names.sorted().enumerated().filter { $0.offset % slices == start }.map(\.element)
    }
}
