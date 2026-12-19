public import Census
public import Command
import GitHub
import HTTP_Client_Network
public import JSON
import Path

extension Census.Server.CLI {
    /// `census settings`: the check settings of one slice of a sweep's repositories, read back from GitHub.
    public struct Settings: Swift.Sendable, Command::Command.`Protocol` {
        public var work: Swift.String
        public var owner: Swift.String
        public var slice: Swift.Int
        public var slices: Swift.Int
        public var only: [Swift.String]

        public init(work: Swift.String = "work", owner: Swift.String = "", slice: Swift.Int = 0, slices: Swift.Int = 1, only: [Swift.String] = []) {
            self.work = work
            self.owner = owner
            self.slice = slice
            self.slices = slices
            self.only = only
        }
    }
}

extension Census.Server.CLI.Settings {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "settings",
            abstract: "Read back from GitHub whether main and the tags are protected and private vulnerability reporting and secret scanning are on.",
            discussion: """
                --work holds heads.json, the sweep's repositories with their owners and heads. For each repository of \
                one slice of it, or of those --only names, it asks GitHub, at the owner its line names (--owner for \
                a line that names none), four questions any reader of a public repository may ask: \
                rules/branches/main, rulesets?includes_parents=true, private-vulnerability-reporting and the \
                repository itself. The token is GH_TOKEN, or else what gh auth token prints. It writes one line for \
                each repository to <work>/settings-1.jsonl, the lines census record reads as the check settings: \
                green when all that is known is set, red with what is not, notrun when GitHub did not answer. GitHub \
                tells only a token with admin rights whether secret scanning is on; without it the line says that \
                secret scanning is not known. It sets nothing. With --slices n the sorted names are read in n \
                slices and --slice says which, so that one run asks GitHub few enough questions for the token's \
                hourly limit.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
            Command::Command.Option(\.owner, name: .long(.literal("owner")), placeholder: "organization", help: .init(abstract: "The owner of a repository whose line in heads.json names none."))
            Command::Command.Option(\.slice, name: .long(.literal("slice")), placeholder: "number", help: .init(abstract: "The slice to read, counted from 0 (default: 0)."))
            Command::Command.Option(\.slices, name: .long(.literal("slices")), placeholder: "count", help: .init(abstract: "How many slices the names are read in (default: 1, every name)."))
            Command::Command.Option.Many(
                \.only,
                name: .long(.literal("only")),
                placeholder: "repository",
                help: .init(abstract: "Read this repository only, and others named so; repeatable.")
            )
        }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let directory = try Census.Server.CLI.directory(work, option: "--work")
            let file = "\(directory.string)/heads.json"
            let heads = Self.heads(owner: owner, try Census.Server.CLI.Record.json(try await Census.Server.CLI.Read.bytes(of: file, option: "--work"), file: "heads.json"))
            let names =
                only.isEmpty
                ? Census.Server.Settings.slice(Swift.Array(heads.keys), number: slice, of: slices)
                : only.filter { heads[$0] != nil }.sorted()
            let github = try Census.Server.Token.read().api(over: .network(limit: 33_554_432, timeout: .seconds(60)))
            var lines = ""
            var counts: [Swift.String: Swift.Int] = [:]
            for name in names {
                let head = heads[name] ?? .init(owner: owner, name: name, sha: "")
                let line = await Self.line(owner: head.owner, name: name, sha: head.sha, github: github.repositories)
                counts[Swift.String(line["state"]), default: 0] += 1
                lines += line.serialize() + "\n"
                print("\(name): settings \(Swift.String(line["state"])) (\(Swift.String(line["detail"])))")
            }
            try await Census.Server.CLI.Read.write(Swift.Array(lines.utf8), to: "\(directory.string)/settings-1.jsonl")
            print("settings of \(names.count) repositories: \(counts.keys.sorted().map { "\($0) \(counts[$0] ?? 0)" }.joined(separator: ", "))")
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}

extension Census.Server.CLI.Settings {
    /// A repository `heads.json` names: its owner, its name and its head.
    public struct Head: Swift.Sendable, Swift.Equatable {
        public var owner: Swift.String
        public var name: Swift.String
        public var sha: Swift.String

        public init(owner: Swift.String, name: Swift.String, sha: Swift.String) {
            self.owner = owner
            self.name = name
            self.sha = sha
        }

        /// The repository as `owner/name`.
        public var repository: Swift.String { "\(owner)/\(name)" }
    }

    /// The head of each repository `heads.json` names, by the repository's name, at the owner its line names, or at
    /// `owner` when it names none.
    public static func heads(owner: Swift.String = "", _ document: JSON) -> [Swift.String: Head] {
        var heads: [Swift.String: Head] = [:]
        for line in document.array ?? [] {
            let name = Swift.String(line["name"])
            let named = Swift.String(line["owner"])
            heads[name] = Head(owner: named.isEmpty ? owner : named, name: name, sha: Swift.String(line["sha"]))
        }
        return heads
    }

    /// The line of the repository `owner`/`name` at `sha`, from what `github` answers; notrun when it does not.
    static func line(
        owner: Swift.String,
        name: Swift.String,
        sha: Swift.String,
        github: some GitHub.Repositories.Interface
    ) async -> JSON {
        guard let repository = GitHub.Repository.Slug("\(owner)/\(name)") else {
            return Census.Server.Settings.notrun(name: name, sha: sha, detail: "\(owner)/\(name) is no repository")
        }
        do throws(GitHub.Failure) {
            let metadata = try await github.metadata(repository)
            let settings = Census.Server.Settings(
                rules: try await github.rules(repository, branch: "main").items,
                rulesets: try await github.rulesets(repository, parents: true).items,
                reporting: try await github.reporting(repository),
                security: metadata.security,
                description: metadata.description
            )
            return settings.line(name: name, sha: sha)
        } catch {
            return Census.Server.Settings.notrun(name: name, sha: sha, detail: "GitHub did not answer about \(repository): \(error)")
        }
    }
}
