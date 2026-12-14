#if IETF_RFC_9110
    public import Census
    public import GitHub
    import HTTP
    import HTTP_Router
    public import Tagged

    extension Census.Pages {
        // UNFROZEN: A request's parts; gains a field for each new query parameter.
        public struct Asked: Swift.Sendable, Swift.Equatable {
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
        init?(_ segments: [Swift.String], query: Query, form: Census.Pages.Form) {
            guard let first = segments.first else { return nil }
            let rest = Swift.Array(segments.dropFirst())
            if first == Self.packages {
                guard let asked = Self.catalogue(rest, query: query, form: form) else { return nil }
                self = asked
                return
            }
            guard first == Self.repositories, let number = query.number("run") else { return nil }
            let run = number.map { Census.Run.ID($0) }
            let call: Census.Pages.Call?
            switch rest.count {
            case 0: call = .worklist(.init(run: run, repository: nil))
            case 1: call = Self.call(rest[0], run: run, query: query)
            case 2: call = .worklist(.init(run: run, repository: Census.Repository.ID("\(rest[0])/\(rest[1])")))
            default: call = nil
            }
            guard let call else { return nil }
            self.init(call: call, form: form)
        }

        private static func catalogue(_ rest: [Swift.String], query: Query, form: Census.Pages.Form) -> Self? {
            switch rest.count {
            case 0:
                guard
                    let stated = query.word("class", of: Census.Repository.Class.self),
                    stated.map(Census.Repository.Class.libraries.contains) ?? true,
                    let order = query.word("sort", of: Census.Catalogue.Order.self),
                    let platform = query.word("platform", of: Census.Catalogue.Platform.self)
                else { return nil }
                return Self(
                    call: .catalogue(.init(stated: stated, name: query.text("name"))),
                    form: form,
                    order: order,
                    platform: platform,
                    organization: query.text("organization").map { GitHub.Owner.Login($0) }
                )

            case 1 where rest[0] == "status":
                return Self(call: .status(.init()), form: form)

            case 2:
                return Self(call: .entry(.init(repository: Census.Repository.ID("\(rest[0])/\(rest[1])"))), form: form)

            case 3:
                let repository = Census.Repository.ID("\(rest[0])/\(rest[1])")
                switch rest[2] {
                case "interface": return Self(call: .symbols(.init(repository: repository)), form: form)
                case "coverage": return Self(call: .coverage(.init(repository: repository)), form: form)
                case "conformances": return Self(call: .conformances(.init(repository: repository)), form: form)
                case "unused": return Self(call: .unused(.init(repository: repository)), form: form)
                default: return nil
                }

            default:
                return nil
            }
        }

        // swift-linter:disable:next function body length
        // REASON: one case per page under the root, each reading its own parameters; `address` prints them back.
        private static func call(_ page: Swift.String, run: Census.Run.ID?, query: Query) -> Census.Pages.Call? {
            switch page {
            case "findings":
                guard let slug = query.text("rule") else { return .findings(.init(run: run, rule: nil)) }
                return Census.Rule.allCases.first { Census.Pages.slug($0) == slug }.map { .findings(.init(run: run, rule: $0)) }

            case "runs":
                return .runs(.init())

            case "checks":
                guard let kind = query.word("kind", of: Census.Check.Kind.self), let state = query.word("state", of: Census.Check.State.self)
                else { return nil }
                return .checks(.init(repository: query.repository(), kind: kind, state: state))

            case "lint":
                guard let tool = query.word("tool", of: Census.Lint.Tool.self) else { return nil }
                return .lint(.init(repository: query.repository(), tool: tool))

            case "rules":
                guard let tool = query.word("tool", of: Census.Lint.Tool.self) else { return nil }
                return .rules(.init(repository: query.repository(), tool: tool, rule: query.text("rule")))

            case "sweeps":
                guard let kind = query.word("kind", of: Census.Check.Kind.self), let sweep = query.number("sweep") else { return nil }
                return .sweeps(.init(kind: kind, sweep: sweep.map { Census.Sweep.ID($0) }))

            case "harness":
                return .harness(.init(repository: query.repository(), tool: query.text("tool")))

            case "counts":
                return .counts(.init(repository: query.repository()))

            case "ready":
                return .ready(.init(repository: query.repository()))

            case "placement":
                return .placement(.init(owner: query.text("owner").map { GitHub.Owner.Login($0) }, repository: nil))

            case "thinning":
                return .thinning(.init(run: run, repository: query.repository()))

            case "shapes":
                return .shapes(.init(run: run, repository: query.repository()))

            case "locks":
                return .locks(.init(run: run, repository: query.repository()))

            case "namesakes":
                return .namesakes(.init(run: run, atom: query.repository("atom")))

            case "settled":
                return .settled(.init(run: run, repository: query.repository()))

            case "roles":
                return .roles(.init(run: run, role: query.text("role")))

            case "traits":
                return query.repository().map { .traits(.init(run: run, repository: $0)) }

            case "burden":
                return .burden(.init(run: run, repository: query.repository()))

            case "results", "days":
                guard let repository = query.repository(), let kind = query.word("kind", of: Census.Check.Kind.self) else { return nil }
                return page == "results" ? .results(.init(repository: repository, kind: kind)) : .days(.init(repository: repository, kind: kind))

            default:
                return nil
            }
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
            address(.worklist(.init(run: run, repository: repository)), form: form)
        }

        public static func address(findings rule: Census.Rule?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            address(.findings(.init(run: run, rule: rule)), form: form)
        }

        public static func address(
            catalogue stated: Census.Repository.Class?,
            name: Swift.String? = nil,
            platform: Census.Catalogue.Platform? = nil,
            order: Census.Catalogue.Order? = nil,
            organization: GitHub.Owner.Login? = nil,
            form: Form = .page
        ) -> Swift.String {
            address(
                Asked(
                    call: .catalogue(.init(stated: stated, name: name)),
                    form: form,
                    order: order == .name ? nil : order,
                    platform: platform,
                    organization: organization
                )
            )
        }

        public static func address(entry repository: Census.Repository.ID, form: Form = .page) -> Swift.String {
            address(.entry(.init(repository: repository)), form: form)
        }

        public static func address(interface repository: Census.Repository.ID, form: Form = .page) -> Swift.String {
            address(.symbols(.init(repository: repository)), form: form)
        }

        public static func address(coverage repository: Census.Repository.ID, form: Form = .page) -> Swift.String {
            address(.coverage(.init(repository: repository)), form: form)
        }

        public static func address(conformances repository: Census.Repository.ID, form: Form = .page) -> Swift.String {
            address(.conformances(.init(repository: repository)), form: form)
        }

        public static func address(unused repository: Census.Repository.ID, form: Form = .page) -> Swift.String {
            address(.unused(.init(repository: repository)), form: form)
        }

        public static func address(status form: Form) -> Swift.String {
            address(.status(.init()), form: form)
        }

        public static func address(runs form: Form) -> Swift.String {
            address(.runs(.init()), form: form)
        }

        public static func address(
            checks repository: Census.Repository.ID?,
            kind: Census.Check.Kind? = nil,
            state: Census.Check.State? = nil,
            form: Form = .page
        ) -> Swift.String {
            address(.checks(.init(repository: repository, kind: kind, state: state)), form: form)
        }

        public static func address(harness repository: Census.Repository.ID?, tool: Swift.String? = nil, form: Form = .page) -> Swift.String {
            address(.harness(.init(repository: repository, tool: tool)), form: form)
        }

        public static func address(traits repository: Census.Repository.ID, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            address(.traits(.init(run: run, repository: repository)), form: form)
        }

        public static func address(burden repository: Census.Repository.ID?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            address(.burden(.init(run: run, repository: repository)), form: form)
        }

        public static func address(placement owner: GitHub.Owner.Login?, form: Form = .page) -> Swift.String {
            address(.placement(.init(owner: owner, repository: nil)), form: form)
        }

        public static func address(thinning repository: Census.Repository.ID?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            address(.thinning(.init(run: run, repository: repository)), form: form)
        }

        public static func address(shapes repository: Census.Repository.ID?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            address(.shapes(.init(run: run, repository: repository)), form: form)
        }

        public static func address(locks repository: Census.Repository.ID?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            address(.locks(.init(run: run, repository: repository)), form: form)
        }

        public static func address(namesakes atom: Census.Repository.ID?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            address(.namesakes(.init(run: run, atom: atom)), form: form)
        }

        public static func address(settled repository: Census.Repository.ID?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            address(.settled(.init(run: run, repository: repository)), form: form)
        }

        public static func address(roles role: Swift.String?, run: Census.Run.ID? = nil, form: Form = .page) -> Swift.String {
            address(.roles(.init(run: run, role: role)), form: form)
        }

        public static func address(counts repository: Census.Repository.ID?, form: Form = .page) -> Swift.String {
            address(.counts(.init(repository: repository)), form: form)
        }

        public static func address(ready repository: Census.Repository.ID?, form: Form = .page) -> Swift.String {
            address(.ready(.init(repository: repository)), form: form)
        }

        public static func address(lint repository: Census.Repository.ID?, tool: Census.Lint.Tool? = nil, form: Form = .page) -> Swift.String {
            address(.lint(.init(repository: repository, tool: tool)), form: form)
        }

        public static func address(
            rules repository: Census.Repository.ID?,
            tool: Census.Lint.Tool? = nil,
            rule: Swift.String? = nil,
            form: Form = .page
        ) -> Swift.String {
            address(.rules(.init(repository: repository, tool: tool, rule: rule)), form: form)
        }

        public static func address(sweeps kind: Census.Check.Kind?, sweep: Census.Sweep.ID? = nil, form: Form = .page) -> Swift.String {
            address(.sweeps(.init(kind: kind, sweep: sweep)), form: form)
        }

        public static func address(results repository: Census.Repository.ID, kind: Census.Check.Kind? = nil, form: Form = .page) -> Swift.String {
            address(.results(.init(repository: repository, kind: kind)), form: form)
        }

        public static func address(days repository: Census.Repository.ID, kind: Census.Check.Kind? = nil, form: Form = .page) -> Swift.String {
            address(.days(.init(repository: repository, kind: kind)), form: form)
        }

        static func address(_ call: Call, form: Form) -> Swift.String {
            address(Asked(call: call, form: form))
        }

        static func address(_ asked: Asked) -> Swift.String {
            do throws(HTTP.Router.Error) {
                return try asked.printed
            } catch {
                return root
            }
        }
    }
#endif
