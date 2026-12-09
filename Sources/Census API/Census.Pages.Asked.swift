#if IETF_RFC_9110
    public import Census
    public import GitHub
    public import IETF_RFC_9110
    public import Tagged

    extension Census.Pages {
        /// What a request asks of the census's pages: the call and the form it is wanted in.
        ///
        /// The pages live under ``Census/Pages/root``. `GET /repositories` is the work list of every repository,
        /// `/repositories/<owner>/<name>` that of one repository, `/repositories/findings` the findings,
        /// `/repositories/runs` the runs, `/repositories/checks` the latest checks, `/repositories/lint` the latest lint
        /// counts, `/repositories/rules` the lint counts by rule, `/repositories/sweeps` the sweeps,
        /// `/repositories/harness` the latest results of the harness, `/repositories/counts` the allocation counts,
        /// `/repositories/ready` whether each repository is ready for its tag, and `/repositories/results` and
        /// `/repositories/days` the results and days of one repository, and `/repositories/placement` where each repository is
        /// held, with `?owner=<login>` those of one owner. `?run=<number>` asks an earlier run, and
        /// `?rule=<rule>` on the findings one rule, spelled with hyphens (`package-cycle`). The checks take
        /// `?repository=<owner>/<name>`, `?kind=<kind>` and `?state=<state>`, and the lint counts `?repository=` and
        /// `?tool=<tool>`; the rules also `?rule=<rule>`; the sweeps `?kind=` and `?sweep=<number>`; the harness
        /// `?repository=` and `?tool=<tool>`; the counts and readiness `?repository=`; the results and days `?repository=`, which they need, and `?kind=`. The
        /// last segment with `.json` asks the JSON copy.
        public struct Asked: Swift.Sendable {
            public let call: Call
            public let form: Form
            public let order: Census.Catalogue.Order?
            public let platform: Census.Catalogue.Platform?

            public init(
                call: Call,
                form: Form,
                order: Census.Catalogue.Order? = nil,
                platform: Census.Catalogue.Platform? = nil
            ) {
                self.call = call
                self.form = form
                self.order = order
                self.platform = platform
            }
        }
    }

    extension Census.Pages {
        /// Where the census's pages of work are served: the work list, the findings, the runs, the checks and the rest.
        public static let root = "/repositories"

        /// Where the catalogue is served: `/packages` the libraries, with `?class=<class>` those of one class and
        /// `?name=<text>` those whose name holds the text; `/packages/<owner>/<name>` one library; `/packages/status`
        /// how the libraries stand.
        public static let catalogue = "/packages"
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
                        platform: platform
                    )

                case 1 where segments[0] == "status":
                    self.init(call: .status(.init()), form: form)

                case 2:
                    self.init(call: .entry(.init(repository: Census.Repository.ID("\(segments[0])/\(segments[1])"))), form: form)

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

        /// The parameters of a query, by name; a name given twice keeps its last value. A value is decoded: its `+` is
        /// a space and its `%XX` the byte it encodes, so `repository=rule-codes%2Fbuffer` names `rule-codes/buffer` as
        /// `repository=rule-codes/buffer` does, and `rule=compound+type+name` the rule `compound type name`.
        static func query(_ text: Swift.String) -> [Swift.String: Swift.String] {
            var parameters: [Swift.String: Swift.String] = [:]
            for pair in text.split(separator: "&") {
                let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                parameters[Swift.String(parts[0])] = parts.count == 2 ? decoded(Swift.String(parts[1])) : ""
            }
            return parameters
        }

        /// `text` with each `+` written as a space and each `%XX` as the byte it encodes; a `%` that encodes no byte
        /// stays as it is.
        static func decoded(_ text: Swift.String) -> Swift.String {
            var bytes: [Swift.UInt8] = []
            let utf8 = Swift.Array(text.utf8)
            var index = 0
            func hex(_ byte: Swift.UInt8) -> Swift.UInt8? {
                switch byte {
                case 0x30...0x39: byte - 0x30
                case 0x41...0x46: byte - 0x41 + 10
                case 0x61...0x66: byte - 0x61 + 10
                default: nil
                }
            }
            while index < utf8.count {
                let byte = utf8[index]
                if byte == 0x2B {
                    bytes.append(0x20)
                } else if byte == 0x25, index + 2 < utf8.count, let high = hex(utf8[index + 1]), let low = hex(utf8[index + 2]) {
                    bytes.append(high << 4 | low)
                    index += 2
                } else {
                    bytes.append(byte)
                }
                index += 1
            }
            return Swift.String(decoding: bytes, as: Swift.UTF8.self)
        }

        /// `text` as a query's value spells it: each byte but a letter, a digit, `-`, `.`, `_`, `~` and `/` as `%XX`.
        static func encoded(_ text: Swift.String) -> Swift.String {
            var spelled = ""
            for byte in text.utf8 {
                switch byte {
                case 0x30...0x39, 0x41...0x5A, 0x61...0x7A, 0x2D, 0x2E, 0x5F, 0x7E, 0x2F:
                    spelled.unicodeScalars.append(Swift.Unicode.Scalar(byte))

                default:
                    let digits = Swift.Array("0123456789ABCDEF".utf8)
                    spelled += "%" + Swift.String(decoding: [digits[Swift.Int(byte >> 4)], digits[Swift.Int(byte & 0xF)]], as: Swift.UTF8.self)
                }
            }
            return spelled
        }
    }

    extension Census.Pages {
        /// Where `pages` say `repository` is held; none when it is not placed, or is not shown.
        public static func placed(_ repository: Census.Repository.ID, in pages: Census.Pages) async throws(Census.Absence) -> Census.Placement? {
            do throws(Census.Absence) {
                return try await pages.placement(owner: nil, repository: repository).first
            } catch .notFound {
                return nil
            }
        }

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

        /// The address of the catalogue, of every class or of `class`, of every name or of those that hold `name`,
        /// targeting `platform` when given, ordered by `order` when given.
        public static func address(
            catalogue stated: Census.Repository.Class?,
            name: Swift.String? = nil,
            platform: Census.Catalogue.Platform? = nil,
            order: Census.Catalogue.Order? = nil,
            form: Form = .page
        ) -> Swift.String {
            var parameters: [Swift.String] = []
            if let stated { parameters.append("class=\(stated.description)") }
            if let name, !name.isEmpty { parameters.append("name=\(Asked.encoded(name))") }
            if let platform { parameters.append("platform=\(platform.rawValue)") }
            if let order, order != .name { parameters.append("sort=\(order.rawValue)") }
            return catalogue + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        /// The address of the catalogue's entry of `repository`.
        public static func address(entry repository: Census.Repository.ID, form: Form = .page) -> Swift.String {
            catalogue + "/" + repository.underlying + (form == .json ? ".json" : "")
        }

        /// The address of how the catalogue's libraries stand.
        public static func address(status form: Form) -> Swift.String {
            catalogue + "/status" + (form == .json ? ".json" : "")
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

        /// The address of the latest results of the harness in `repository`, or in every repository, for `tool`, or for
        /// every tool.
        public static func address(harness repository: Census.Repository.ID?, tool: Swift.String? = nil, form: Form = .page) -> Swift.String {
            var parameters: [Swift.String] = []
            if let repository { parameters.append("repository=\(repository.underlying)") }
            if let tool { parameters.append("tool=\(tool)") }
            return root + "/harness" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        /// The address of the trait sets of `repository`'s manifests in `run`, or in the latest run.
        public static func address(traits repository: Census.Repository.ID, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            var parameters = ["repository=\(repository.underlying)"]
            if let run { parameters.append("run=\(run.underlying)") }
            return root + "/traits" + (form == .json ? ".json" : "") + "?" + parameters.joined(separator: "&")
        }

        /// The address of where each repository of `owner`, or of every owner, is held.
        public static func address(placement owner: GitHub.Owner.Login?, form: Form = .page) -> Swift.String {
            root + "/placement" + (form == .json ? ".json" : "") + (owner.map { "?owner=\(Asked.encoded($0.underlying))" } ?? "")
        }

        /// The address of the top-layer thinning signals of `repository`, or of every repository, in `run`, or in the
        /// latest run.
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

        /// The address of the allocation counts of `repository`, or of every repository.
        public static func address(counts repository: Census.Repository.ID?, form: Form = .page) -> Swift.String {
            root + "/counts" + (form == .json ? ".json" : "") + (repository.map { "?repository=\($0.underlying)" } ?? "")
        }

        /// The address of whether `repository`, or every repository, is ready for its tag.
        public static func address(ready repository: Census.Repository.ID?, form: Form = .page) -> Swift.String {
            root + "/ready" + (form == .json ? ".json" : "") + (repository.map { "?repository=\($0.underlying)" } ?? "")
        }

        /// The address of the latest lint counts of `repository`, or of every repository, for `tool`, or for every
        /// tool.
        public static func address(lint repository: Census.Repository.ID?, tool: Census.Lint.Tool? = nil, form: Form = .page) -> Swift.String {
            var parameters: [Swift.String] = []
            if let repository { parameters.append("repository=\(repository.underlying)") }
            if let tool { parameters.append("tool=\(tool.rawValue)") }
            return root + "/lint" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        /// The address of the lint counts by rule: of `repository`, or of the fleet, for `tool` and `rule`, or for
        /// every tool and rule.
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

        /// The address of the sweeps of `kind`, or of every kind, or of the one sweep `sweep`.
        public static func address(sweeps kind: Census.Check.Kind?, sweep: Census.Sweep.ID? = nil, form: Form = .page) -> Swift.String {
            var parameters: [Swift.String] = []
            if let kind { parameters.append("kind=\(kind.rawValue)") }
            if let sweep { parameters.append("sweep=\(sweep.underlying)") }
            return root + "/sweeps" + (form == .json ? ".json" : "") + (parameters.isEmpty ? "" : "?" + parameters.joined(separator: "&"))
        }

        /// The address of the results of `repository` in the last 14 days, of `kind` or of every kind.
        public static func address(results repository: Census.Repository.ID, kind: Census.Check.Kind? = nil, form: Form = .page) -> Swift.String {
            root + "/results" + (form == .json ? ".json" : "") + "?repository=\(repository.underlying)" + (kind.map { "&kind=\($0.description)" } ?? "")
        }

        /// The address of the days of `repository` in the last 90 days, of `kind` or of every kind.
        public static func address(days repository: Census.Repository.ID, kind: Census.Check.Kind? = nil, form: Form = .page) -> Swift.String {
            root + "/days" + (form == .json ? ".json" : "") + "?repository=\(repository.underlying)" + (kind.map { "&kind=\($0.description)" } ?? "")
        }

        static func address(_ tail: Swift.String, run: Census.Run.ID?, form: Form) -> Swift.String {
            root + tail + (form == .json ? ".json" : "") + (run.map { "?run=\($0.underlying)" } ?? "")
        }
    }
#endif
