#if RFC_9110
    public import Census
    public import IETF_RFC_9110
    public import Tagged

    extension Census.Pages {
        /// What a request asks of the census's pages: the call and the form it is wanted in.
        ///
        /// The pages live under ``Census/Pages/root``. `GET /repositories` is the work list of every repository,
        /// `/repositories/<owner>/<name>` that of one repository, `/repositories/findings` the findings and
        /// `/repositories/runs` the runs. `?run=<number>` asks an earlier run, and `?rule=<rule>` on the findings one
        /// rule, spelled with hyphens (`layer-direction`). The last segment with `.json` asks the JSON copy.
        public struct Asked: Swift.Sendable {
            public let call: Call
            public let form: Form

            public init(call: Call, form: Form) {
                self.call = call
                self.form = form
            }
        }
    }

    extension Census.Pages {
        /// Where the census's pages are served.
        public static let root = "/repositories"
    }

    extension Census.Pages.Asked {
        /// What `request` asks; nil when it asks none of the census's pages.
        public init?<Content>(_ request: IETF.RFC.`9110`.Message.Request<Content>) {
            guard request.method == .get || request.method == .head, let reference = request.target.reference else { return nil }
            let parts = reference.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
            var path = Swift.String(parts[0])
            let root = Census.Pages.root
            var form = Census.Pages.Form.page
            if path.hasSuffix(".json") {
                path.removeLast(".json".count)
                form = .json
            }
            guard path == root || path.hasPrefix(root + "/") else { return nil }
            let segments = path.dropFirst(root.count).split(separator: "/").map(Swift.String.init)
            let query = parts.count == 2 ? Self.query(Swift.String(parts[1])) : [:]
            var run: Census.Run.ID?
            if let text = query["run"] {
                guard let number = Swift.Int(text), number > 0 else { return nil }
                run = Census.Run.ID(number)
            }
            switch segments.count {
            case 0:
                self.init(call: .worklist(.init(run: run, repository: nil)), form: form)

            case 1 where segments[0] == "findings":
                var rule: Census.Rule?
                if let text = query["rule"] {
                    guard let named = Census.Rule.allCases.first(where: { Census.Pages.slug($0) == text }) else { return nil }
                    rule = named
                }
                self.init(call: .findings(.init(run: run, rule: rule)), form: form)

            case 1 where segments[0] == "runs":
                self.init(call: .runs(.init()), form: form)

            case 2:
                self.init(call: .worklist(.init(run: run, repository: Census.Repository.ID("\(segments[0])/\(segments[1])"))), form: form)

            default:
                return nil
            }
        }

        /// The parameters of a query, by name; a name given twice keeps its last value.
        static func query(_ text: Swift.String) -> [Swift.String: Swift.String] {
            var parameters: [Swift.String: Swift.String] = [:]
            for pair in text.split(separator: "&") {
                let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                parameters[Swift.String(parts[0])] = parts.count == 2 ? Swift.String(parts[1]) : ""
            }
            return parameters
        }
    }

    extension Census.Pages {
        /// A rule as an address spells it: its name with hyphens for spaces.
        public static func slug(_ rule: Census.Rule) -> Swift.String {
            Swift.String(rule.rawValue.map { $0 == " " ? "-" : $0 })
        }

        /// The address of the work list of `repository`, or of every repository, in `run`, or in the latest run.
        public static func address(worklist repository: Census.Repository.ID?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            address(repository.map { "/" + $0.underlying } ?? "", run: run, form: form)
        }

        /// The address of what `rule`, or every rule, finds in `run`, or in the latest run.
        public static func address(findings rule: Census.Rule?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            var parameters: [Swift.String] = []
            if let run { parameters.append("run=\(run.underlying)") }
            if let rule { parameters.append("rule=\(slug(rule))") }
            return root + "/findings" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        /// The address of the runs.
        public static func address(runs form: Form) -> Swift.String {
            root + "/runs" + (form == .json ? ".json" : "")
        }

        static func address(_ tail: Swift.String, run: Census.Run.ID?, form: Form) -> Swift.String {
            root + tail + (form == .json ? ".json" : "") + (run.map { "?run=\($0.underlying)" } ?? "")
        }
    }
#endif
