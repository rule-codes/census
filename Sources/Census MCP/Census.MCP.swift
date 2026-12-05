#if MCP
    public import Census
    import Census_API
    import Census_Inventory
    public import JSON
    public import MCP
    import Operation
    import Tagged

    extension Census {
        /// The census's pages as MCP tools: one tool per question of ``Census/Pages``, each answering the JSON copy of
        /// its page. An agent asks without a secret, as a reader of the pages does.
        public enum MCP {}
    }

    extension Census.MCP {
        /// The MCP server over `pages`.
        public static func server(_ pages: Census.Pages, version: Swift.String) -> LinuxFoundation.ModelContextProtocol.Server {
            LinuxFoundation.ModelContextProtocol.Server(
                name: "census",
                version: version,
                instructions: """
                    census holds facts about the rule-codes fleet of Swift packages and asks the fleet rules of them. \
                    census_worklist is what there is to do, package by package; census_findings what each rule finds; \
                    census_runs the runs stored. Every answer is the latest run unless a run number is given.
                    """,
                tools: tools(pages)
            )
        }

        /// One tool per question, each building the call the page builds and answering its JSON copy.
        static func tools(_ pages: Census.Pages) -> [LinuxFoundation.ModelContextProtocol.Server.Tool] {
            let run: (Swift.String, JSON) = ("run", .object([("type", "integer"), ("description", "The run asked; the latest when not given.")]))
            let repository: (Swift.String, JSON) = (
                "repository", .object([("type", "string"), ("description", "owner/name of one repository, such as rule-codes/buffer; every repository when not given.")])
            )
            let rule: (Swift.String, JSON) = (
                "rule", .object([("type", "string"), ("enum", .array(Census.Rule.allCases.map { .string($0.description) })), ("description", "One rule; every rule when not given.")])
            )
            return [
                tool("census_worklist", "What there is to do in the fleet: each finding with the action of its rule, by package.", [run, repository]) { arguments throws(Refusal) in
                    .worklist(.init(run: try Self.run(arguments), repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }))
                },
                tool("census_findings", "What the fleet rules find, rule by rule.", [run, rule]) { arguments throws(Refusal) in
                    var named: Census.Rule?
                    if let text = Self.text(arguments["rule"]) {
                        guard let found = Census.Rule(rawValue: text) else { throw .unreadable("rule \(text) is none of the rules") }
                        named = found
                    }
                    return .findings(.init(run: try Self.run(arguments), rule: named))
                },
                tool("census_runs", "The runs stored, oldest first.", []) { _ throws(Refusal) in
                    .runs(.init())
                },
            ].map { $0(pages) }
        }
    }

    extension Census.MCP {
        /// A tool named `name` whose arguments make a call by `calling`, answered as the call's page is.
        static func tool(
            _ name: Swift.String,
            _ description: Swift.String,
            _ properties: [(Swift.String, JSON)],
            calling: @escaping @Sendable (JSON) throws(Refusal) -> Census.Pages.Call
        ) -> @Sendable (Census.Pages) -> LinuxFoundation.ModelContextProtocol.Server.Tool {
            { pages in
                LinuxFoundation.ModelContextProtocol.Server.Tool.init(name: name, description: description, input: .object([("type", "object"), ("properties", .object(properties))]), environment: true ? .unmodified : .modified, call: { arguments in
                    let call: Census.Pages.Call
                    do throws(Refusal) {
                        call = try calling(arguments)
                    } catch {
                        switch error {
                        case .unreadable(let reason): return failure(reason)
                        }
                    }
                    do {
                        return LinuxFoundation.ModelContextProtocol.Tool.Call.Result(value: try await Self.answer(call, from: pages), layout: .pretty)
                    } catch Census.Absence.notFound {
                        return failure("not held by the census")
                    } catch {
                        return failure("the census could not be read just now; try again")
                    }
                })
            }
        }

        /// The JSON copy of what `call` answers: the same as its page's.
        public static func answer(_ call: Census.Pages.Call, from pages: Census.Pages) async throws(Census.Absence) -> JSON {
            switch call {
            case .worklist(let application):
                JSON(try await pages.worklist(run: application.input.run, repository: application.input.repository))

            case .findings(let application):
                JSON(findings: try await pages.findings(run: application.input.run, rule: application.input.rule))

            case .runs: JSON(runs: try await pages.runs())
            }
        }

        static func failure(_ text: Swift.String) -> LinuxFoundation.ModelContextProtocol.Tool.Call.Result {
            LinuxFoundation.ModelContextProtocol.Tool.Call.Result(value: .object([("error", .string(text))]), outcome: .failed, layout: .pretty)
        }

        /// The run `arguments` name, when they name one.
        static func run(_ arguments: JSON) throws(Refusal) -> Census.Run.ID? {
            guard !arguments["run"].isNull else { return nil }
            guard let number = Swift.Int(arguments["run"]), number > 0 else { throw .unreadable("run is no run number") }
            return Census.Run.ID(number)
        }

        /// A string argument, when it is given and not empty.
        static func text(_ json: JSON) -> Swift.String? {
            let text = Swift.String(json)
            return text.isEmpty ? nil : text
        }
    }
#endif
