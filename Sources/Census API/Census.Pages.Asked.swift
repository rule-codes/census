#if IETF_RFC_9110
    public import Census
    public import GitHub
    public import IETF_RFC_9110
    public import Tagged
    import WHATWG_URL_Form_Encoding

    extension Census.Pages {
        // UNFROZEN: A request's parts; gains a field for each new query parameter.
        public struct Asked: Swift.Sendable {
            public let call: Call
            public let form: Form
            public let order: Census.Catalogue.Order?
            public let platform: Census.Catalogue.Platform?
            public let organization: GitHub.Owner.Login?

            public init(
                call: Call,
                form: Form,
                order: Census.Catalogue.Order? = nil,
                platform: Census.Catalogue.Platform? = nil,
                organization: GitHub.Owner.Login? = nil
            ) {
                self.call = call
                self.form = form
                self.order = order
                self.platform = platform
                self.organization = organization
            }
        }
    }

    extension Census.Pages {
        public static let root = "/repositories"

        public static let catalogue = "/packages"
    }

    extension Census.Pages.Asked {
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
            let query = parts.count == 2 ? Self.query(Swift.String(parts[1])) : [:]
            let catalogue = Census.Pages.catalogue
            if path == catalogue || path.hasPrefix(catalogue + "/") {
                let segments = path.dropFirst(catalogue.count).split(separator: "/").map(Swift.String.init)
                switch segments.count {
                case 0:
                    var stated: Census.Repository.Class?
                    if let text = query["class"], !text.isEmpty {
                        guard let named = Census.Repository.Class(rawValue: text), Census.Repository.Class.libraries.contains(named)
                        else { return nil }
                        stated = named
                    }
                    var order: Census.Catalogue.Order?
                    if let text = query["sort"], !text.isEmpty {
                        guard let named = Census.Catalogue.Order(rawValue: text) else { return nil }
                        order = named
                    }
                    var platform: Census.Catalogue.Platform?
                    if let text = query["platform"], !text.isEmpty {
                        guard let named = Census.Catalogue.Platform(rawValue: text) else { return nil }
                        platform = named
                    }
                    self.init(
                        call: .catalogue(.init(stated: stated, name: query["name"].flatMap { $0.isEmpty ? nil : $0 })),
                        form: form,
                        order: order,
                        platform: platform,
                        organization: query["organization"].flatMap { $0.isEmpty ? nil : GitHub.Owner.Login($0) }
                    )

                case 1 where segments[0] == "status":
                    self.init(call: .status(.init()), form: form)

                case 2:
                    self.init(call: .entry(.init(repository: Census.Repository.ID("\(segments[0])/\(segments[1])"))), form: form)

                case 3 where segments[2] == "interface":
                    self.init(call: .symbols(.init(repository: Census.Repository.ID("\(segments[0])/\(segments[1])"))), form: form)

                case 3 where segments[2] == "coverage":
                    self.init(call: .coverage(.init(repository: Census.Repository.ID("\(segments[0])/\(segments[1])"))), form: form)

                case 3 where segments[2] == "conformances":
                    self.init(call: .conformances(.init(repository: Census.Repository.ID("\(segments[0])/\(segments[1])"))), form: form)

                case 3 where segments[2] == "unused":
                    self.init(call: .unused(.init(repository: Census.Repository.ID("\(segments[0])/\(segments[1])"))), form: form)

                default:
                    return nil
                }
                return
            }
            guard path == root || path.hasPrefix(root + "/") else { return nil }
            let segments = path.dropFirst(root.count).split(separator: "/").map(Swift.String.init)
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

            case 1 where segments[0] == "rules":
                var tool: Census.Lint.Tool?
                if let text = query["tool"] {
                    guard let named = Census.Lint.Tool(rawValue: text) else { return nil }
                    tool = named
                }
                let rule = query["rule"].flatMap { $0.isEmpty ? nil : $0 }
                self.init(call: .rules(.init(repository: query["repository"].map { Census.Repository.ID($0) }, tool: tool, rule: rule)), form: form)

            case 1 where segments[0] == "sweeps":
                var kind: Census.Check.Kind?
                if let text = query["kind"] {
                    guard let named = Census.Check.Kind(rawValue: text) else { return nil }
                    kind = named
                }
                var sweep: Census.Sweep.ID?
                if let text = query["sweep"] {
                    guard let number = Swift.Int(text), number > 0 else { return nil }
                    sweep = Census.Sweep.ID(number)
                }
                self.init(call: .sweeps(.init(kind: kind, sweep: sweep)), form: form)

            case 1 where segments[0] == "harness":
                let tool = query["tool"].flatMap { $0.isEmpty ? nil : $0 }
                self.init(call: .harness(.init(repository: query["repository"].map { Census.Repository.ID($0) }, tool: tool)), form: form)

            case 1 where segments[0] == "counts":
                self.init(call: .counts(.init(repository: query["repository"].map { Census.Repository.ID($0) })), form: form)

            case 1 where segments[0] == "ready":
                self.init(call: .ready(.init(repository: query["repository"].map { Census.Repository.ID($0) })), form: form)

            case 1 where segments[0] == "placement":
                let owner = query["owner"].flatMap { $0.isEmpty ? nil : GitHub.Owner.Login($0) }
                self.init(call: .placement(.init(owner: owner, repository: nil)), form: form)

            case 1 where segments[0] == "thinning":
                let repository = query["repository"].flatMap { $0.isEmpty ? nil : Census.Repository.ID($0) }
                self.init(call: .thinning(.init(run: run, repository: repository)), form: form)

            case 1 where segments[0] == "shapes":
                let repository = query["repository"].flatMap { $0.isEmpty ? nil : Census.Repository.ID($0) }
                self.init(call: .shapes(.init(run: run, repository: repository)), form: form)

            case 1 where segments[0] == "locks":
                let repository = query["repository"].flatMap { $0.isEmpty ? nil : Census.Repository.ID($0) }
                self.init(call: .locks(.init(run: run, repository: repository)), form: form)

            case 1 where segments[0] == "namesakes":
                let atom = query["atom"].flatMap { $0.isEmpty ? nil : Census.Repository.ID($0) }
                self.init(call: .namesakes(.init(run: run, atom: atom)), form: form)

            case 1 where segments[0] == "settled":
                let repository = query["repository"].flatMap { $0.isEmpty ? nil : Census.Repository.ID($0) }
                self.init(call: .settled(.init(run: run, repository: repository)), form: form)

            case 1 where segments[0] == "roles":
                self.init(call: .roles(.init(run: run, role: query["role"].flatMap { $0.isEmpty ? nil : $0 })), form: form)

            case 1 where segments[0] == "traits":
                guard let repository = query["repository"], !repository.isEmpty else { return nil }
                self.init(call: .traits(.init(run: run, repository: Census.Repository.ID(repository))), form: form)

            case 1 where segments[0] == "results" || segments[0] == "days":
                guard let repository = query["repository"], !repository.isEmpty else { return nil }
                var kind: Census.Check.Kind?
                if let text = query["kind"] {
                    guard let named = Census.Check.Kind(rawValue: text) else { return nil }
                    kind = named
                }
                let id = Census.Repository.ID(repository)
                if segments[0] == "results" {
                    self.init(call: .results(.init(repository: id, kind: kind)), form: form)
                } else {
                    self.init(call: .days(.init(repository: id, kind: kind)), form: form)
                }

            case 2:
                self.init(call: .worklist(.init(run: run, repository: Census.Repository.ID("\(segments[0])/\(segments[1])"))), form: form)

            default:
                return nil
            }
        }

        static func query(_ text: Swift.String) -> [Swift.String: Swift.String] {
            var parameters: [Swift.String: Swift.String] = [:]
            for (name, value) in WHATWG.Form_URL_Encoded.parse(text) {
                parameters[name] = value
            }
            return parameters
        }

        static func encoded(_ text: Swift.String) -> Swift.String {
            WHATWG.Form_URL_Encoded.PercentEncoding.encode(text, space: .percentEscaped)
        }
    }

    extension Census.Pages {
        public static func placed(_ repository: Census.Repository.ID, in pages: Census.Pages) async throws(Census.Absence) -> Census.Placement? {
            do throws(Census.Absence) {
                return try await pages.placement(owner: nil, repository: repository).first
            } catch .notFound {
                return nil
            }
        }

        public static func slug(_ rule: Census.Rule) -> Swift.String {
            Swift.String(rule.rawValue.map { $0 == " " ? "-" : $0 })
        }

        public static func address(worklist repository: Census.Repository.ID?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            address(repository.map { "/" + $0.underlying } ?? "", run: run, form: form)
        }

        public static func address(findings rule: Census.Rule?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            var parameters: [Swift.String] = []
            if let run { parameters.append("run=\(run.underlying)") }
            if let rule { parameters.append("rule=\(slug(rule))") }
            return root + "/findings" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(
            catalogue stated: Census.Repository.Class?,
            name: Swift.String? = nil,
            platform: Census.Catalogue.Platform? = nil,
            order: Census.Catalogue.Order? = nil,
            organization: GitHub.Owner.Login? = nil,
            form: Form = .page
        ) -> Swift.String {
            var parameters: [Swift.String] = []
            if let organization { parameters.append("organization=\(Asked.encoded(organization.underlying))") }
            if let stated { parameters.append("class=\(stated.description)") }
            if let name, !name.isEmpty { parameters.append("name=\(Asked.encoded(name))") }
            if let platform { parameters.append("platform=\(platform.rawValue)") }
            if let order, order != .name { parameters.append("sort=\(order.rawValue)") }
            return catalogue + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(entry repository: Census.Repository.ID, form: Form = .page) -> Swift.String {
            catalogue + "/" + repository.underlying + (form == .json ? ".json" : "")
        }

        public static func address(interface repository: Census.Repository.ID, form: Form = .page) -> Swift.String {
            catalogue + "/" + repository.underlying + "/interface" + (form == .json ? ".json" : "")
        }

        public static func address(coverage repository: Census.Repository.ID, form: Form = .page) -> Swift.String {
            catalogue + "/" + repository.underlying + "/coverage" + (form == .json ? ".json" : "")
        }

        public static func address(conformances repository: Census.Repository.ID, form: Form = .page) -> Swift.String {
            catalogue + "/" + repository.underlying + "/conformances" + (form == .json ? ".json" : "")
        }

        public static func address(unused repository: Census.Repository.ID, form: Form = .page) -> Swift.String {
            catalogue + "/" + repository.underlying + "/unused" + (form == .json ? ".json" : "")
        }

        public static func address(status form: Form) -> Swift.String {
            catalogue + "/status" + (form == .json ? ".json" : "")
        }

        public static func address(runs form: Form) -> Swift.String {
            root + "/runs" + (form == .json ? ".json" : "")
        }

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

        public static func address(harness repository: Census.Repository.ID?, tool: Swift.String? = nil, form: Form = .page) -> Swift.String {
            var parameters: [Swift.String] = []
            if let repository { parameters.append("repository=\(repository.underlying)") }
            if let tool { parameters.append("tool=\(tool)") }
            return root + "/harness" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(traits repository: Census.Repository.ID, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            var parameters = ["repository=\(repository.underlying)"]
            if let run { parameters.append("run=\(run.underlying)") }
            return root + "/traits" + (form == .json ? ".json" : "") + "?" + parameters.joined(separator: "&")
        }

        public static func address(placement owner: GitHub.Owner.Login?, form: Form = .page) -> Swift.String {
            root + "/placement" + (form == .json ? ".json" : "") + (owner.map { "?owner=\(Asked.encoded($0.underlying))" } ?? "")
        }

        public static func address(
            thinning repository: Census.Repository.ID?,
            run: Census.Run.ID? = nil,
            form: Form = .page
        ) -> Swift.String {
            var parameters: [Swift.String] = []
            if let run { parameters.append("run=\(run.underlying)") }
            if let repository { parameters.append("repository=\(repository.underlying)") }
            return root + "/thinning" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(
            shapes repository: Census.Repository.ID?,
            run: Census.Run.ID? = nil,
            form: Form = .page
        ) -> Swift.String {
            var parameters: [Swift.String] = []
            if let run { parameters.append("run=\(run.underlying)") }
            if let repository { parameters.append("repository=\(repository.underlying)") }
            return root + "/shapes" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(
            locks repository: Census.Repository.ID?,
            run: Census.Run.ID? = nil,
            form: Form = .page
        ) -> Swift.String {
            var parameters: [Swift.String] = []
            if let run { parameters.append("run=\(run.underlying)") }
            if let repository { parameters.append("repository=\(repository.underlying)") }
            return root + "/locks" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(
            namesakes atom: Census.Repository.ID?,
            run: Census.Run.ID? = nil,
            form: Form = .page
        ) -> Swift.String {
            var parameters: [Swift.String] = []
            if let run { parameters.append("run=\(run.underlying)") }
            if let atom { parameters.append("atom=\(atom.underlying)") }
            return root + "/namesakes" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(
            settled repository: Census.Repository.ID?,
            run: Census.Run.ID? = nil,
            form: Form = .page
        ) -> Swift.String {
            var parameters: [Swift.String] = []
            if let run { parameters.append("run=\(run.underlying)") }
            if let repository { parameters.append("repository=\(repository.underlying)") }
            return root + "/settled" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(
            roles role: Swift.String?,
            run: Census.Run.ID? = nil,
            form: Form = .page
        ) -> Swift.String {
            var parameters: [Swift.String] = []
            if let run { parameters.append("run=\(run.underlying)") }
            if let role, !role.isEmpty { parameters.append("role=\(Asked.encoded(role))") }
            return root + "/roles" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(counts repository: Census.Repository.ID?, form: Form = .page) -> Swift.String {
            root + "/counts" + (form == .json ? ".json" : "") + (repository.map { "?repository=\($0.underlying)" } ?? "")
        }

        public static func address(ready repository: Census.Repository.ID?, form: Form = .page) -> Swift.String {
            root + "/ready" + (form == .json ? ".json" : "") + (repository.map { "?repository=\($0.underlying)" } ?? "")
        }

        public static func address(lint repository: Census.Repository.ID?, tool: Census.Lint.Tool? = nil, form: Form = .page) -> Swift.String {
            var parameters: [Swift.String] = []
            if let repository { parameters.append("repository=\(repository.underlying)") }
            if let tool { parameters.append("tool=\(tool.rawValue)") }
            return root + "/lint" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(
            rules repository: Census.Repository.ID?,
            tool: Census.Lint.Tool? = nil,
            rule: Swift.String? = nil,
            form: Form = .page
        ) -> Swift.String {
            var parameters: [Swift.String] = []
            if let repository { parameters.append("repository=\(repository.underlying)") }
            if let tool { parameters.append("tool=\(tool.rawValue)") }
            if let rule { parameters.append("rule=\(Asked.encoded(rule))") }
            return root + "/rules" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(sweeps kind: Census.Check.Kind?, sweep: Census.Sweep.ID? = nil, form: Form = .page) -> Swift.String {
            var parameters: [Swift.String] = []
            if let kind { parameters.append("kind=\(kind.rawValue)") }
            if let sweep { parameters.append("sweep=\(sweep.underlying)") }
            return root + "/sweeps" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        public static func address(results repository: Census.Repository.ID, kind: Census.Check.Kind? = nil, form: Form = .page) -> Swift.String {
            root + "/results" + (form == .json ? ".json" : "") + "?repository=\(repository.underlying)" + (kind.map { "&kind=\($0.description)" } ?? "")
        }

        public static func address(days repository: Census.Repository.ID, kind: Census.Check.Kind? = nil, form: Form = .page) -> Swift.String {
            root + "/days" + (form == .json ? ".json" : "") + "?repository=\(repository.underlying)" + (kind.map { "&kind=\($0.description)" } ?? "")
        }

        static func address(_ tail: Swift.String, run: Census.Run.ID?, form: Form) -> Swift.String {
            root + tail + (form == .json ? ".json" : "") + (run.map { "?run=\($0.underlying)" } ?? "")
        }
    }
#endif
