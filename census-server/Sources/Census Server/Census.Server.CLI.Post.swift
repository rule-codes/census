import Byte
public import Census
import Census_Refresh
public import Command
import Environment
import HTTP
import HTTP_Client
import HTTP_Client_Network
import IETF_RFC_3986
import IETF_RFC_9110
import JSON

extension Census.Server.CLI {
    /// `census post`: sweep records, harness records, reader documents or listings of where repositories are held, sent
    /// to a census, each signed with the census's secret.
    public struct Post: Swift.Sendable, Command::Command.`Protocol` {
        public var kind: Swift.String
        public var census: Swift.String
        public var strict: Swift.Bool
        public var files: [Swift.String]

        public init(
            kind: Swift.String = "sweep",
            census: Swift.String = "",
            strict: Swift.Bool = false,
            files: [Swift.String] = []
        ) {
            self.kind = kind
            self.census = census
            self.strict = strict
            self.files = files
        }
    }
}

extension Census.Server.CLI.Post {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "post",
            abstract: "Send sweep records, harness records, reader documents or listings to a census, each signed with its secret.",
            discussion: """
                --kind sweep sends each record to <census>/sweeps, oldest first as given, and leaves out a probe's or a \
                partial sweep's record (under records/<platform>-probe or -partial): the census does not hold one. \
                --kind plan sends the plan of a sweep that starts to <census>/sweeps/plans. \
                --kind harness sends each record of the harness to <census>/harness. \
                --kind reading sends each document of census read to <census>, which stores it as a run. --kind placement \
                sends each listing of census place to <census>/placement. --kind interface sends each record of census \
                interface to <census>/interface. --kind coverage, conformances and unused send each record of census \
                report of that kind to <census>/coverage, <census>/conformances and <census>/unused. Each body is \
                signed with CENSUS_READING_SECRET in X-Hub-Signature-256. A record the census does not take is a warning \
                and the command ends well, so that a sweep never fails on its post; with --strict, and always for \
                documents and listings, the command fails when one was not taken or the secret is not set. One line per file goes to \
                standard output, then the counts.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(\.kind, name: .long(.literal("kind")), placeholder: "sweep|plan|harness|reading|placement|interface|coverage|conformances|unused", help: .init(abstract: "What the files are."))
            Command::Command.Option(\.census, name: .long(.literal("census")), placeholder: "address", help: .init(abstract: "The census's hook; <CENSUS_SITE>/hooks/census when not given."))
            Command::Command.Flag(\.strict, name: .long(.literal("strict")), help: .init(abstract: "Fail when a record was not taken."))
            Command::Command.Positional.Many(\.files, name: "files", placeholder: "file", help: .init(abstract: "The records or documents, in the order they are sent."))
        }
    }

    public mutating func validate() throws(Command::Command.Error) {
        if census.isEmpty { census = Census.Server.CLI.site("hooks/census") }
        guard !census.isEmpty else { throw .validationFailed(reason: "post needs --census or CENSUS_SITE") }
        guard ["sweep", "plan", "harness", "reading", "placement", "interface"].contains(kind) || Census.Server.CLI.Report.kinds.contains(kind) else {
            throw .validationFailed(reason: "--kind is sweep, plan, harness, reading, placement, interface, coverage, conformances or unused")
        }
    }

    public mutating func run() async throws(Command::Command.Error) {
        let sweep = kind == "sweep"
        let strict = self.strict || kind == "reading" || kind == "placement" || kind == "interface" || Census.Server.CLI.Report.kinds.contains(kind)
        guard let secret = Environment.read("CENSUS_READING_SECRET"), !secret.isEmpty else {
            Census.Server.CLI.say("::warning::the secret CENSUS_READING_SECRET is not set: nothing is posted")
            if strict { throw .exit(code: 1) }
            return
        }
        let address = kind == "reading" ? census : "\(census)/\(sweep ? "sweeps" : kind == "plan" ? "sweeps/plans" : kind)"
        let content = "application/vnd.census.\(kind)+json"
        let http = HTTP.Client.network(limit: 33_554_432, timeout: .seconds(120))
        var taken = 0
        var missed = 0
        for file in files {
            // A sweep of some repositories only, or one a part of which did not run, is not held by the census.
            if sweep && (file.contains("-probe/") || file.contains("-partial/")) {
                print(JSON.object([("file", .string(file)), ("posted", .bool(false)), ("why", .string("a probe or a partial sweep"))]).serialize())
                continue
            }
            let answer: Swift.String
            do throws(Census.Server.Error) {
                let body = try await Census.Server.CLI.Read.bytes(of: file, option: "a file")
                answer = try await Self.send(body, to: address, content: content, secret: secret, http: http)
                taken += 1
                print(JSON.object([("file", .string(file)), ("posted", .bool(true)), ("answer", .string(answer))]).serialize())
            } catch {
                missed += 1
                Census.Server.CLI.say("::warning::the census did not take \(file): \(error)")
            }
        }
        print(JSON.object([("taken", .number(taken)), ("missed", .number(missed))]).serialize())
        if strict && missed > 0 { throw .exit(code: 1) }
    }
}

extension Census.Server.CLI.Post {
    /// Sends `body` to `address`, signed with `secret`, at most five times while it fails; what the census answered
    /// to the one it took.
    static func send(
        _ body: [Swift.UInt8],
        to address: Swift.String,
        content: Swift.String,
        secret: Swift.String,
        http: HTTP.Client
    ) async throws(Census.Server.Error) -> Swift.String {
        let resource: IETF.RFC.`3986`.URI
        do throws(IETF.RFC.`3986`.Error) {
            resource = try IETF.RFC.`3986`.URI(address)
        } catch {
            throw .configuration("--census \(address) is no address: \(error)")
        }
        var headers = IETF.RFC.`9110`.Message.Headers()
        do throws(IETF.RFC.`9110`.Field.Error) {
            headers.append(try .init(name: "Content-Type", value: content))
            headers.append(try .init(name: Census.Refresh.Hook.signature, value: Census.Refresh.Hook.signature(of: body, secret: secret)))
            headers.append(try .init(name: "User-Agent", value: "census"))
        } catch {
            throw .configuration("a header could not be written: \(error)")
        }
        let message = IETF.RFC.`9110`.Message.Request<[Byte]>(
            method: .post,
            target: .resource(resource),
            headers: headers,
            content: body.map { Byte($0) }
        )
        var failure = "not sent"
        for _ in 0..<5 {
            do throws(HTTP.Client.Error) {
                let response = try await http.send(message)
                let text = Swift.String(decoding: (response.content ?? []).map(\.underlying), as: Swift.UTF8.self)
                if response.status.isSuccessful { return text }
                failure = "\(response.status.code) \(text.prefix(300))"
                // A refusal is the census's answer; only a server's failure is worth sending again.
                if response.status.code < 500 { break }
            } catch {
                failure = "\(error)"
            }
        }
        throw .configuration(failure)
    }
}
