#if Store && Rules
    import Cardinal
    public import Census
    import GitHub
    import Tagged

    extension Census.Run.Reading {
        /// What the rules find in ``Census/Run/Reading/unsound``, and its kind packages.
        public enum Unsound {}
    }

    extension Census.Run.Reading.Unsound {
        /// What the rules find in ``Census/Run/Reading/unsound`` with ``placements``, in the order the rules and their
        /// answers give.
        public static var findings: [Census.Finding] {
            let findings: [Census.Finding] = [
                .init(rule: .packageCycle, package: Census.Laws.package("alpha"), detail: Census.Laws.package("alpha-beta").underlying),
                .init(rule: .packageCycle, package: Census.Laws.package("alpha-beta"), detail: Census.Laws.package("alpha").underlying),
                .init(rule: .packageCycle, package: Census.Laws.package("gamma"), detail: Census.Laws.package("alpha").underlying),
                .init(rule: .duplicatePath, package: Census.Laws.package("gamma"), detail: "Alpha.Beta"),
                .init(rule: .kindPackage, package: Census.Laws.package("alpha-delta"), detail: Census.Laws.package("alpha").underlying),
                .init(rule: .gluePackage, package: Census.Laws.package("alpha-gamma"), detail: "alphagamma"),
                .init(
                    rule: .unreadManifest,
                    package: .init("\(Census.Laws.package("gamma"))/Broken"),
                    detail: "invented: the manifest does not evaluate"
                ),
                .init(rule: .classPlacement, package: Census.Laws.package("gamma"), detail: "atom"),
                .init(rule: .privateDependency, package: Census.Laws.package("zeta"), detail: "rule-codes/secret"),
            ]
            return Census.Rule.allCases.flatMap { rule in Census.Rule.ordered(findings.filter { $0.rule == rule }) }
        }

        /// The kind packages of ``Census/Run/Reading/unsound`` and where each stands.
        public static var kinds: [Census.Kind] {
            [
                .init(package: Census.Laws.package("alpha-beta"), parent: Census.Laws.package("alpha"), standing: .cycle),
                .init(package: Census.Laws.package("alpha-delta"), parent: Census.Laws.package("alpha"), standing: .fold, round: 1),
            ]
        }

        /// Where the repositories of ``Census/Run/Reading/unsound`` are held: its libraries public, and the repository
        /// `rule-codes/secret`, which `zeta` depends on, private. Each states the class the fleet reads it with.
        public static var placements: [Census.Placement] {
            func stated(_ words: String) -> Census.Repository.Class? {
                Census.Run.Reading.unsound.revisions.first { $0.revision.repository.id.underlying == Census.Laws.slug(words).description }?.class
            }
            return ["alpha", "alpha-beta", "gamma", "alpha-delta", "alpha-gamma", "zeta", "kappa"].map { words -> Census.Placement in
                Census.Placement(repository: Census.Laws.slug(words), visibility: .public, archived: false, statement: .init(class: stated(words)))
            } + [.init(repository: Census.Laws.slug("secret"), visibility: .private, archived: false, statement: .init(class: .atom))]
        }
    }
#endif
