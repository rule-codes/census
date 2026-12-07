import Async_Fanout
public import Census
import Census_Inventory
import Census_Reader
import Census_Refresh
public import Command
import File_System
import JSON
import Tagged
import Thread
import Time

extension Census.Server.CLI {
    /// `census read`: what moved in a fleet, read and written as documents for a census elsewhere to store.
    public struct Read: Swift.Sendable, Command::Command.`Protocol` {
        public var cache: Swift.String
        public var pushed: Swift.String
        public var held: Swift.String
        public var described: Swift.String
        public var out: Swift.String
        public var documents: Swift.Int
        public var remote: Swift.String
        public var scratch: Swift.String
        public var jobs: Swift.Int

        public init(
            cache: Swift.String = "",
            pushed: Swift.String = "",
            held: Swift.String = "",
            described: Swift.String = "",
            out: Swift.String = "",
            documents: Swift.Int = 10,
            remote: Swift.String = "https://github.com/",
            scratch: Swift.String = "",
            jobs: Swift.Int = 4
        ) {
            self.cache = cache
            self.pushed = pushed
            self.held = held
            self.described = described
            self.out = out
            self.documents = documents
            self.remote = remote
            self.scratch = scratch
            self.jobs = jobs
        }
    }
}

extension Census.Server.CLI.Read {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "read",
            abstract: "Read the repositories a census does not hold at their pushed heads, and write them as documents.",
            discussion: """
                --pushed is a file that states the fleet's pushed heads, {"owner/name": "<commit>"}. --held is what the \
                census answers when asked what it holds, {"reader": 3, "heads": {"owner/name": "<commit>"}}; without it \
                every repository is read. --described is a file that states the one line GitHub shows of each \
                repository, {"owner/name": "<description>"}; a repository it does not name has none. The repositories whose head the census does not hold are fetched into --cache \
                and read there, as census ingest reads them. They are written into --out as reading-0001.json and so on, \
                each a document of at most --documents repositories that the census stores as one run. Nothing is \
                written when nothing moved. A census that stores another reader's version is not written for: the \
                command fails and says so. One line goes to standard output: how many repositories were read and how \
                many documents were written.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.cache,
                name: .long(.literal("cache")),
                placeholder: "directory",
                help: .init(abstract: "The directory of clones the repositories are fetched into.")
            )
            Command::Command.Option(
                \.pushed,
                name: .long(.literal("pushed")),
                placeholder: "file",
                help: .init(abstract: "The fleet's pushed heads, as one JSON object of owner/name and commit.")
            )
            Command::Command.Option(
                \.held,
                name: .long(.literal("held")),
                placeholder: "file",
                help: .init(abstract: "What the census holds, as it answers; every repository is read without it.")
            )
            Command::Command.Option(
                \.described,
                name: .long(.literal("described")),
                placeholder: "file",
                help: .init(abstract: "The one line GitHub shows of each repository, as one JSON object of owner/name and description.")
            )
            Command::Command.Option(
                \.out,
                name: .long(.literal("out")),
                placeholder: "directory",
                help: .init(abstract: "Where the documents are written.")
            )
            Command::Command.Option(
                \.documents,
                name: .long(.literal("documents")),
                placeholder: "count",
                help: .init(abstract: "The most repositories one document holds.")
            )
            Command::Command.Option(
                \.remote,
                name: .long(.literal("remote")),
                placeholder: "prefix",
                help: .init(abstract: "What a remote is spelled with before owner/name.git.")
            )
            Command::Command.Option(
                \.scratch,
                name: .long(.literal("scratch")),
                placeholder: "directory",
                help: .init(abstract: "Where manifests are evaluated; a directory under TMPDIR unless given.")
            )
            Command::Command.Option(
                \.jobs,
                name: .long(.literal("jobs")),
                placeholder: "count",
                help: .init(abstract: "How many repositories are fetched, manifests evaluated and files parsed at once.")
            )
        }
    }

    public mutating func validate() throws(Command::Command.Error) {
        guard !cache.isEmpty, !pushed.isEmpty, !out.isEmpty else { throw .validationFailed(reason: "read needs --cache, --pushed and --out") }
        guard documents > 0 else { throw .validationFailed(reason: "--documents is at least 1") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            Census.Server.CLI.quiet()
            let now = Census.Server.Clock.now()
            let clones = try Census.Server.CLI.directory(cache, option: "--cache", creating: true)
            let written = try Census.Server.CLI.directory(out, option: "--out", creating: true)
            guard let heads = Census.Refresh.Held.heads(parsing: try await Self.bytes(of: pushed, option: "--pushed")) else {
                throw .configuration("--pushed \(pushed) is no JSON object of owner/name and commit")
            }
            var holding = Census.Refresh.Held(reader: Census.Revision.Facts.version, heads: [:])
            if !held.isEmpty {
                guard let stated = Census.Refresh.Held(parsing: try await Self.bytes(of: held, option: "--held")) else {
                    throw .configuration("--held \(held) is not what a census answers")
                }
                holding = stated
            }
            guard holding.reader == Census.Revision.Facts.version else {
                throw .configuration(
                    "the census stores reader version \(holding.reader.underlying) and this reader is version \(Census.Revision.Facts.version.underlying): release the census's server first"
                )
            }
            let moved = Census.Refresh.Held.moved(among: heads, beyond: holding)
            guard !moved.isEmpty else {
                Census.Server.CLI.say("nothing moved: the census holds all \(heads.count) repositories at their pushed heads")
                print(JSON.object([("repositories", .number(0)), ("documents", .number(0))]).serialize())
                return
            }
            Census.Server.CLI.say("\(moved.count) of \(heads.count) repositories moved")
            let roster: Census.Reader.Roster
            do throws(Census.Reader.Error) {
                roster = try Census.Reader.Roster(names: moved.map(\.underlying))
            } catch {
                throw .reader(error)
            }
            var descriptions: [Swift.String: Swift.String] = [:]
            if !described.isEmpty {
                guard let stated = Census.Refresh.Held.heads(parsing: try await Self.bytes(of: described, option: "--described")) else {
                    throw .configuration("--described \(described) is no JSON object of owner/name and description")
                }
                for (repository, description) in stated where !description.isEmpty {
                    descriptions[repository.underlying.lowercased()] = description
                }
            }
            var reading = try await Census.Server.Source.heads(Census.Reader.Cache(directory: clones, remote: remote), roster).reading(
                name: "\(now.seconds)",
                at: now,
                scratch: scratch.isEmpty ? Census.Server.CLI.scratch(at: now.seconds) : scratch,
                fanout: .init(jobs: Cardinal(UInt(clamping: jobs))),
                progress: Census.Server.CLI.say
            )
            for index in reading.revisions.indices {
                reading.revisions[index].description = descriptions[reading.revisions[index].revision.repository.id.underlying.lowercased()]
            }
            let dirty = reading.revisions.filter(\.revision.dirty).map(\.revision.repository.id)
            guard dirty.isEmpty else { throw .dirty(dirty) }
            let read = Swift.Set(reading.revisions.map { $0.revision.repository.id.underlying.lowercased() })
            let unread = moved.filter { !read.contains($0.underlying.lowercased()) }
            if !unread.isEmpty {
                Census.Server.CLI.say("moved and not in the reading: \(unread.map(\.underlying).joined(separator: ", "))")
            }
            let parts = Census.Run.Reading.parts(of: reading, holding: Cardinal(Swift.UInt(documents)))
            for (offset, part) in parts.enumerated() {
                let number = Swift.String(offset + 1)
                let name = "reading-" + Swift.String(repeating: "0", count: Swift.max(0, 4 - number.count)) + number + ".json"
                try await Self.write(Census.Inventory.Document.bytes(of: .init(part)), to: "\(written.string)/\(name)")
            }
            print(JSON.object([("repositories", .number(reading.revisions.count)), ("documents", .number(parts.count))]).serialize())
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}

extension Census.Server.CLI.Read {
    /// The bytes of the file `text` names, read on a thread made for it.
    static func bytes(of text: Swift.String, option: Swift.String) async throws(Census.Server.Error) -> [Swift.UInt8] {
        let path: File.Path
        do throws(File.Path.Error) {
            path = try File.Path(text)
        } catch {
            throw .configuration("\(option) \(text) is not a path: \(error)")
        }
        do throws(Either<Thread.Pool.Error, File.System.Read.Full.Error>) {
            return try await Thread.Pool.shared.run { () throws(File.System.Read.Full.Error) in
                try File(path).read.bytes().map(\.bitPattern)
            }
        } catch {
            throw .configuration("cannot read \(option) \(text): \(error)")
        }
    }

    /// Writes `bytes` to the file `text` names, whole or not at all, on a thread made for it.
    static func write(_ bytes: [Swift.UInt8], to text: Swift.String) async throws(Census.Server.Error) {
        let path: File.Path
        do throws(File.Path.Error) {
            path = try File.Path(text)
        } catch {
            throw .configuration("\(text) is not a path: \(error)")
        }
        do throws(Either<Thread.Pool.Error, File.System.Write.Atomic.Error>) {
            try await Thread.Pool.shared.run { () throws(File.System.Write.Atomic.Error) in
                try File(path).write.atomic(contentsOf: bytes.lazy.map { Byte(bitPattern: $0) })
            }
        } catch {
            throw .configuration("cannot write \(text): \(error)")
        }
    }
}
