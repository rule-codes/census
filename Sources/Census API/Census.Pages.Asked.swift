#if RFC_9110
    public import Census
    public import IETF_RFC_9110
    public import Tagged

    extension Census.Pages {
        /// What a request asks of the census's pages: the call and the form it is wanted in.
        ///
        /// The pages live under ``Census/Pages/root``. `GET /repositories` is the work list of every repository,
        /// `/repositories/<owner>/<name>` that of one repository, `/repositories/findings` the findings,
        /// `/repositories/runs` the runs, `/repositories/checks` the latest checks and `/repositories/lint` the latest lint
        /// counts. `?run=<number>` asks an earlier run, and `?rule=<rule>` on the findings one rule, spelled with hyphens
        /// (`layer-direction`). The checks take `?repository=<owner>/<name>`, `?kind=<kind>` and `?state=<state>`, and the
        /// lint counts `?repository=` and `?tool=<tool>`. The last segment with `.json` asks the JSON copy.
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

            case 1 where segments[0] == "checks":
                var kind: Census.Check.Kind?
                if let text = query["kind"] {
                    guard let named = Census.Check.Kind(rawValue: text) else { return nil }
                    kind = named
                }
                var state: Census.Check.State?
                if let text = query["state"] {
                    guard let named = Census.Check.State(rawValue: text) else { return nil }
                    state = named
                }
                self.init(call: .checks(.init(repository: query["repository"].map { Census.Repository.ID($0) }, kind: kind, state: state)), form: form)

            case 1 where segments[0] == "lint":
                var tool: Census.Lint.Tool?
                if let text = query["tool"] {
                    guard let named = Census.Lint.Tool(rawValue: text) else { return nil }
                    tool = named
                }
                self.init(call: .lint(.init(repository: query["repository"].map { Census.Repository.ID($0) }, tool: tool)), form: form)

            case 2:
                self.init(call: .worklist(.init(run: run, repository: Census.Repository.ID("\(segments[0])/\(segments[1])"))), form: form)

            default:
                return nil
            }
        }

        /// The parameters of a query, by name; a name given twice keeps its last value. A value's `%2F` is a `/`, so
        /// `repository=rule-codes%2Fbuffer` names `rule-codes/buffer` as `repository=rule-codes/buffer` does.
        static func query(_ text: Swift.String) -> [Swift.String: Swift.String] {
            var parameters: [Swift.String: Swift.String] = [:]
            for pair in text.split(separator: "&") {
                let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                parameters[Swift.String(parts[0])] = parts.count == 2 ? slashed(Swift.String(parts[1])) : ""
            }
            return parameters
        }

        /// `text` with each `%2F` or `%2f` written as the `/` it encodes.
        static func slashed(_ text: Swift.String) -> Swift.String {
            text.split(separator: "%2F", omittingEmptySubsequences: false)
                .flatMap { $0.split(separator: "%2f", omittingEmptySubsequences: false) }
                .joined(separator: "/")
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

        /// The address of the latest checks of `repository`, or of every repository, of `kind` and in `state`, or of
        /// every kind and in every state.
        public static func address(
            checks repository: Census.Repository.ID?,
            kind: Census.Check.Kind? = nil,
            state: Census.Check.State? = nil,
            form: Form = .page
        ) -> Swift.String {
            var parameters: [Swift.String] = []
            if let repository { parameters.append("repository=\(repository.underlying)") }
            if let kind { parameters.append("kind=\(kind.rawValue)") }
            if let state { parameters.append("state=\(state.rawValue)") }
            return root + "/checks" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        /// The address of the latest lint counts of `repository`, or of every repository, for `tool`, or for every
        /// tool.
        public static func address(lint repository: Census.Repository.ID?, tool: Census.Lint.Tool? = nil, form: Form = .page) -> Swift.String {
            var parameters: [Swift.String] = []
            if let repository { parameters.append("repository=\(repository.underlying)") }
            if let tool { parameters.append("tool=\(tool.rawValue)") }
            return root + "/lint" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        static func address(_ tail: Swift.String, run: Census.Run.ID?, form: Form) -> Swift.String {
            root + tail + (form == .json ? ".json" : "") + (run.map { "?run=\($0.underlying)" } ?? "")
        }
    }
#endif
