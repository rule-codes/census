#if IETF_RFC_9110
    public import Census
    public import Coder
    public import HTTP
    public import HTTP_Router
    public import IETF_RFC_9110

    extension Census.Pages.Page {
        public struct Router: Swift.Sendable {
            public init() {}
        }
    }

    extension Census.Pages.Page.Router: Coding {
        public typealias Input = HTTP.Router.Request
        public typealias Output = Census.Pages.Page
        public typealias Buffer = HTTP.Router.Request
        public typealias Failure = HTTP.Router.Error

        @HTTP.Router.Builder<Census.Pages.Page>
        public var body: some HTTP.Router.`Protocol`<Census.Pages.Page> {
            Self.repositories
            Self.packages
        }

        @HTTP.Router.Builder<Census.Pages.Page>
        static var repositories: some HTTP.Router.`Protocol`<Census.Pages.Page> {
            Self.lists
            Self.runs
        }

        @HTTP.Router.Builder<Census.Pages.Page>
        static var lists: some HTTP.Router.`Protocol`<Census.Pages.Page> {
            Optic.Case.Coder(Census.Pages.Page.prisms.worklist) {
                .get
                HTTP.Segment("repositories")
                Census.Pages.End()
                Census.Pages.Parameter.run
            }
            Optic.Case.Coder(Census.Pages.Page.cases.repository) {
                .get
                HTTP.Segment("repositories")
                Census.Repository.Segments()
                Census.Pages.End()
                Census.Pages.Parameter.run
            }
            Optic.Case.Coder(Census.Pages.Page.cases.findings) {
                .get
                HTTP.Segments("repositories/findings")
                Census.Pages.End()
                Census.Pages.Parameter.run
                Census.Pages.Parameter.rule
            }
            Optic.Case.Coder(Census.Pages.Page.prisms.runs) {
                .get
                HTTP.Segments("repositories/runs")
                Census.Pages.End()
            }
            Optic.Case.Coder(Census.Pages.Page.cases.checks) {
                .get
                HTTP.Segments("repositories/checks")
                Census.Pages.End()
                Census.Pages.Parameter.repository()
                Census.Pages.Parameter.kind
                Census.Pages.Parameter.state
            }
            Optic.Case.Coder(Census.Pages.Page.cases.lint) {
                .get
                HTTP.Segments("repositories/lint")
                Census.Pages.End()
                Census.Pages.Parameter.repository()
                Census.Pages.Parameter.tool
            }
            Optic.Case.Coder(Census.Pages.Page.cases.rules) {
                .get
                HTTP.Segments("repositories/rules")
                Census.Pages.End()
                Census.Pages.Parameter.repository()
                Census.Pages.Parameter.tool
                Census.Pages.Parameter.text("rule")
            }
            Optic.Case.Coder(Census.Pages.Page.cases.sweeps) {
                .get
                HTTP.Segments("repositories/sweeps")
                Census.Pages.End()
                Census.Pages.Parameter.kind
                Census.Pages.Parameter.sweep
                Census.Pages.Parameter.limit
            }
            Optic.Case.Coder(Census.Pages.Page.cases.harness) {
                .get
                HTTP.Segments("repositories/harness")
                Census.Pages.End()
                Census.Pages.Parameter.repository()
                Census.Pages.Parameter.text("tool")
            }
            Optic.Case.Coder(Census.Pages.Page.cases.loosenings) {
                .get
                HTTP.Segments("repositories/loosenings")
                Census.Pages.End()
                Census.Pages.Parameter.repository()
            }
            Optic.Case.Coder(Census.Pages.Page.cases.traits) {
                .get
                HTTP.Segments("repositories/traits")
                Census.Pages.End()
                Census.Pages.Parameter.required
                Census.Pages.Parameter.run
            }
            Optic.Case.Coder(Census.Pages.Page.cases.burden) {
                .get
                HTTP.Segments("repositories/burden")
                Census.Pages.End()
                Census.Pages.Parameter.repository()
                Census.Pages.Parameter.run
            }
            Optic.Case.Coder(Census.Pages.Page.prisms.counts) {
                .get
                HTTP.Segments("repositories/counts")
                Census.Pages.End()
                Census.Pages.Parameter.repository()
            }
            Optic.Case.Coder(Census.Pages.Page.prisms.ready) {
                .get
                HTTP.Segments("repositories/ready")
                Census.Pages.End()
                Census.Pages.Parameter.repository()
            }
            Optic.Case.Coder(Census.Pages.Page.cases.results) {
                .get
                HTTP.Segments("repositories/results")
                Census.Pages.End()
                Census.Pages.Parameter.required
                Census.Pages.Parameter.kind
                Census.Pages.Parameter.limit
            }
            Optic.Case.Coder(Census.Pages.Page.cases.days) {
                .get
                HTTP.Segments("repositories/days")
                Census.Pages.End()
                Census.Pages.Parameter.required
                Census.Pages.Parameter.kind
            }
            Optic.Case.Coder(Census.Pages.Page.prisms.placement) {
                .get
                HTTP.Segments("repositories/placement")
                Census.Pages.End()
                Census.Pages.Parameter.owner
            }
        }

        @HTTP.Router.Builder<Census.Pages.Page>
        static var runs: some HTTP.Router.`Protocol`<Census.Pages.Page> {
            Optic.Case.Coder(Census.Pages.Page.cases.thinning) {
                .get
                HTTP.Segments("repositories/thinning")
                Census.Pages.End()
                Census.Pages.Parameter.run
                Census.Pages.Parameter.repository()
            }
            Optic.Case.Coder(Census.Pages.Page.cases.shapes) {
                .get
                HTTP.Segments("repositories/shapes")
                Census.Pages.End()
                Census.Pages.Parameter.run
                Census.Pages.Parameter.repository()
            }
            Optic.Case.Coder(Census.Pages.Page.cases.locks) {
                .get
                HTTP.Segments("repositories/locks")
                Census.Pages.End()
                Census.Pages.Parameter.run
                Census.Pages.Parameter.repository()
            }
            Optic.Case.Coder(Census.Pages.Page.cases.namesakes) {
                .get
                HTTP.Segments("repositories/namesakes")
                Census.Pages.End()
                Census.Pages.Parameter.run
                Census.Pages.Parameter.repository("atom")
            }
            Optic.Case.Coder(Census.Pages.Page.cases.settled) {
                .get
                HTTP.Segments("repositories/settled")
                Census.Pages.End()
                Census.Pages.Parameter.run
                Census.Pages.Parameter.repository()
            }
            Optic.Case.Coder(Census.Pages.Page.cases.roles) {
                .get
                HTTP.Segments("repositories/roles")
                Census.Pages.End()
                Census.Pages.Parameter.run
                Census.Pages.Parameter.text("role")
            }
        }

        @HTTP.Router.Builder<Census.Pages.Page>
        static var packages: some HTTP.Router.`Protocol`<Census.Pages.Page> {
            Optic.Case.Coder(Census.Pages.Page.cases.catalogue) {
                .get
                HTTP.Segment("packages")
                Census.Pages.End()
                Census.Pages.Parameter.stated
                Census.Pages.Parameter.text("name")
                Census.Pages.Page.Shown.Fields()
            }
            Optic.Case.Coder(Census.Pages.Page.prisms.status) {
                .get
                HTTP.Segments("packages/status")
                Census.Pages.End()
            }
            Optic.Case.Coder(Census.Pages.Page.prisms.entry) {
                .get
                HTTP.Segment("packages")
                Census.Repository.Segments()
                Census.Pages.End()
            }
            Optic.Case.Coder(Census.Pages.Page.prisms.interface) {
                .get
                HTTP.Segment("packages")
                Census.Repository.Segments()
                HTTP.Segment("interface")
                Census.Pages.End()
            }
            Optic.Case.Coder(Census.Pages.Page.prisms.coverage) {
                .get
                HTTP.Segment("packages")
                Census.Repository.Segments()
                HTTP.Segment("coverage")
                Census.Pages.End()
            }
            Optic.Case.Coder(Census.Pages.Page.prisms.conformances) {
                .get
                HTTP.Segment("packages")
                Census.Repository.Segments()
                HTTP.Segment("conformances")
                Census.Pages.End()
            }
            Optic.Case.Coder(Census.Pages.Page.prisms.unused) {
                .get
                HTTP.Segment("packages")
                Census.Repository.Segments()
                HTTP.Segment("unused")
                Census.Pages.End()
            }
        }
    }

    extension Census.Pages.Page: HTTP.Routable {
        public static var router: Router {
            return Router()
        }
    }

    extension Census.Pages.Page {
        public var address: Swift.String {
            do throws(HTTP.Router.Error) {
                return try HTTP.target(Self.self, for: self).reference ?? "/repositories"
            } catch {
                return "/repositories"
            }
        }
    }
#endif
