#if IETF_RFC_9110
    import Cardinal
    public import Census
    public import Coder
    public import GitHub
    public import HTTP
    public import HTTP_Router
    import Tagged

    extension Census.Pages {
        public enum Parameter {}
    }

    extension Census.Pages.Parameter {
        public static var run: some HTTP.Router.`Protocol`<Census.Run.ID?> {
            HTTP.Query.Field<Swift.Int>.Optional("run").map(
                to: { number throws(HTTP.Router.Error) in try Self.positive(number).map { Census.Run.ID($0) } },
                from: { run throws(HTTP.Router.Error) in run?.underlying }
            )
        }

        public static var sweep: some HTTP.Router.`Protocol`<Census.Sweep.ID?> {
            HTTP.Query.Field<Swift.Int>.Optional("sweep").map(
                to: { number throws(HTTP.Router.Error) in try Self.positive(number).map { Census.Sweep.ID($0) } },
                from: { sweep throws(HTTP.Router.Error) in sweep?.underlying }
            )
        }

        public static var limit: some HTTP.Router.`Protocol`<Cardinal?> {
            HTTP.Query.Field<Swift.Int>.Optional("limit").map(
                to: { number throws(HTTP.Router.Error) in try Self.positive(number).map { Cardinal(UInt($0)) } },
                from: { limit throws(HTTP.Router.Error) in limit.map { Swift.Int(clamping: $0) } }
            )
        }

        public static func repository(_ name: Swift.String = "repository") -> some HTTP.Router.`Protocol`<Census.Repository.ID?> {
            HTTP.Query.Field<Swift.String>.Optional(name).map(
                to: { text in text.map { Census.Repository.ID($0) } },
                from: { repository in repository?.underlying }
            )
        }

        public static var required: some HTTP.Router.`Protocol`<Census.Repository.ID> {
            repository().map(
                to: { repository throws(HTTP.Router.Error) in
                    guard let repository else { throw .mismatch }
                    return repository
                },
                from: { repository throws(HTTP.Router.Error) in repository }
            )
        }

        public static var owner: some HTTP.Router.`Protocol`<GitHub.Owner.Login?> {
            HTTP.Query.Field<Swift.String>.Optional("owner").map(
                to: { text in text.map { GitHub.Owner.Login($0) } },
                from: { owner in owner?.underlying }
            )
        }

        public static var rule: some HTTP.Router.`Protocol`<Census.Rule?> {
            HTTP.Query.Field<Swift.String>.Optional("rule").map(
                to: { slug throws(HTTP.Router.Error) in
                    guard let slug else { return nil }
                    guard let rule = Census.Rule.allCases.first(where: { Census.Pages.slug($0) == slug }) else { throw .mismatch }
                    return rule
                },
                from: { rule throws(HTTP.Router.Error) in rule.map(Census.Pages.slug) }
            )
        }

        public static var stated: some HTTP.Router.`Protocol`<Census.Repository.Class?> {
            HTTP.Query.Field<Census.Repository.Class>.Optional("class").map(
                to: { stated throws(HTTP.Router.Error) in
                    guard let stated else { return nil }
                    guard Census.Repository.Class.libraries.contains(stated) else { throw .mismatch }
                    return stated
                },
                from: { stated throws(HTTP.Router.Error) in stated }
            )
        }

        public static func text(_ name: Swift.String) -> HTTP.Query.Field<Swift.String>.Optional {
            HTTP.Query.Field<Swift.String>.Optional(name)
        }

        public static var kind: HTTP.Query.Field<Census.Check.Kind>.Optional { .init("kind") }

        public static var state: HTTP.Query.Field<Census.Check.State>.Optional { .init("state") }

        public static var tool: HTTP.Query.Field<Census.Lint.Tool>.Optional { .init("tool") }

        static func positive(_ number: Swift.Int?) throws(HTTP.Router.Error) -> Swift.Int? {
            guard let number else { return nil }
            guard number > 0 else { throw .mismatch }
            return number
        }
    }

    extension Census.Pages {
        public static func slug(_ rule: Census.Rule) -> Swift.String {
            Swift.String(rule.rawValue.map { $0 == " " ? "-" : $0 })
        }
    }
#endif
