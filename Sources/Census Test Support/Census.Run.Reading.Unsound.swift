#if Store && Rules
    import Cardinal
    public import Census
    import Tagged

    extension Census.Run.Reading {
        /// What the rules find in ``Census/Run/Reading/unsound``, and its kind packages.
        public enum Unsound {}
    }

    extension Census.Run.Reading.Unsound {
        /// What the rules find in ``Census/Run/Reading/unsound``, in the order the rules and their answers give.
        public static var findings: [Census.Finding] { findings(in: .organizations) }

        /// What the rules find in ``Census/Run/Reading/unsound(in:)``, in the order the rules and their answers give: what they find in
        /// ``Census/Run/Reading/unsound``, of the same packages under the names `form` gives them.
        public static func findings(in form: Census.Laws.Form) -> [Census.Finding] {
            let findings: [Census.Finding] = [
                .init(rule: .layerDirection, package: form.package(.molecules, "alpha-beta"), detail: form.identity(.compositions, "gamma")),
                .init(rule: .packageCycle, package: form.package(.atoms, "alpha"), detail: form.package(.molecules, "alpha-beta").underlying),
                .init(rule: .packageCycle, package: form.package(.compositions, "gamma"), detail: form.package(.atoms, "alpha").underlying),
                .init(rule: .packageCycle, package: form.package(.molecules, "alpha-beta"), detail: form.package(.atoms, "alpha").underlying),
                .init(rule: .duplicatePath, package: form.package(.compositions, "gamma"), detail: "Alpha.Beta"),
                .init(rule: .kindPackage, package: form.package(.molecules, "alpha-delta"), detail: form.package(.atoms, "alpha").underlying),
                .init(rule: .gluePackage, package: form.package(.compositions, "alpha-gamma"), detail: "alphagamma"),
                .init(
                    rule: .unreadManifest,
                    package: .init("\(form.package(.compositions, "gamma"))/Broken"),
                    detail: "invented: the manifest does not evaluate"
                ),
                .init(rule: .layerPlacement, package: form.package(.compositions, "gamma"), detail: "atoms"),
            ]
            switch form {
            case .organizations: return findings
            case .one, .both: return Census.Rule.allCases.flatMap { rule in Census.Rule.ordered(findings.filter { $0.rule == rule }) }
            }
        }

        /// The kind packages of ``Census/Run/Reading/unsound`` and where each stands.
        public static var kinds: [Census.Kind] { kinds(in: .organizations) }

        /// The kind packages of ``Census/Run/Reading/unsound(in:)`` and where each stands.
        public static func kinds(in form: Census.Laws.Form) -> [Census.Kind] {
            [
                .init(package: form.package(.molecules, "alpha-beta"), parent: form.package(.atoms, "alpha"), standing: .cycle),
                .init(package: form.package(.molecules, "alpha-delta"), parent: form.package(.atoms, "alpha"), standing: .fold, round: 1),
            ]
        }
    }
#endif
