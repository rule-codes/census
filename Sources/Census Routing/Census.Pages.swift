#if IETF_RFC_9110
    public import Census
    public import GitHub

    extension Census.Pages {
        public static var root: Swift.String {
            Page.worklist(nil).address
        }

        public static func address(worklist repository: Census.Repository.ID?, run: Census.Run.ID? = nil) -> Swift.String {
            (repository.map { Page.repository($0, run) } ?? .worklist(run)).address
        }

        public static func address(findings rule: Census.Rule?, run: Census.Run.ID? = nil) -> Swift.String {
            Page.findings(run, rule).address
        }

        public static func address(
            catalogue stated: Census.Repository.Class?,
            name: Swift.String? = nil,
            platform: Census.Catalogue.Platform? = nil,
            order: Census.Catalogue.Order? = nil,
            organization: GitHub.Owner.Login? = nil
        ) -> Swift.String {
            Page.catalogue(stated, name, .init(organization: organization, platform: platform, order: order == .name ? nil : order)).address
        }

        public static func address(entry repository: Census.Repository.ID) -> Swift.String {
            Page.entry(repository).address
        }

        public static func address(interface repository: Census.Repository.ID) -> Swift.String {
            Page.interface(repository).address
        }

        public static func address(coverage repository: Census.Repository.ID) -> Swift.String {
            Page.coverage(repository).address
        }

        public static func address(conformances repository: Census.Repository.ID) -> Swift.String {
            Page.conformances(repository).address
        }

        public static func address(unused repository: Census.Repository.ID) -> Swift.String {
            Page.unused(repository).address
        }

        public static func address(
            checks repository: Census.Repository.ID?,
            kind: Census.Check.Kind? = nil,
            state: Census.Check.State? = nil
        ) -> Swift.String {
            Page.checks(repository, kind, state).address
        }

        public static func address(harness repository: Census.Repository.ID?, tool: Swift.String? = nil) -> Swift.String {
            Page.harness(repository, tool).address
        }

        public static func address(loosenings repository: Census.Repository.ID?) -> Swift.String {
            Page.loosenings(repository).address
        }

        public static func address(traits repository: Census.Repository.ID, run: Census.Run.ID? = nil) -> Swift.String {
            Page.traits(repository, run).address
        }

        public static func address(burden repository: Census.Repository.ID?, run: Census.Run.ID? = nil) -> Swift.String {
            Page.burden(repository, run).address
        }

        public static func address(placement owner: GitHub.Owner.Login?) -> Swift.String {
            Page.placement(owner).address
        }

        public static func address(thinning repository: Census.Repository.ID?, run: Census.Run.ID? = nil) -> Swift.String {
            Page.thinning(run, repository).address
        }

        public static func address(shapes repository: Census.Repository.ID?, run: Census.Run.ID? = nil) -> Swift.String {
            Page.shapes(run, repository).address
        }

        public static func address(locks repository: Census.Repository.ID?, run: Census.Run.ID? = nil) -> Swift.String {
            Page.locks(run, repository).address
        }

        public static func address(namesakes atom: Census.Repository.ID?, run: Census.Run.ID? = nil) -> Swift.String {
            Page.namesakes(run, atom).address
        }

        public static func address(settled repository: Census.Repository.ID?, run: Census.Run.ID? = nil) -> Swift.String {
            Page.settled(run, repository).address
        }

        public static func address(roles role: Swift.String?, run: Census.Run.ID? = nil) -> Swift.String {
            Page.roles(run, role).address
        }

        public static func address(counts repository: Census.Repository.ID?) -> Swift.String {
            Page.counts(repository).address
        }

        public static func address(ready repository: Census.Repository.ID?) -> Swift.String {
            Page.ready(repository).address
        }

        public static func address(lint repository: Census.Repository.ID?, tool: Census.Lint.Tool? = nil) -> Swift.String {
            Page.lint(repository, tool).address
        }

        public static func address(
            rules repository: Census.Repository.ID?,
            tool: Census.Lint.Tool? = nil,
            rule: Swift.String? = nil
        ) -> Swift.String {
            Page.rules(repository, tool, rule).address
        }

        public static func address(sweeps kind: Census.Check.Kind?, sweep: Census.Sweep.ID? = nil, limit: Cardinal? = nil) -> Swift.String {
            Page.sweeps(kind, sweep, limit).address
        }

        public static func address(results repository: Census.Repository.ID, kind: Census.Check.Kind? = nil, limit: Cardinal? = nil) -> Swift.String {
            Page.results(repository, kind, limit).address
        }

        public static func address(days repository: Census.Repository.ID, kind: Census.Check.Kind? = nil) -> Swift.String {
            Page.days(repository, kind).address
        }
    }
#endif
