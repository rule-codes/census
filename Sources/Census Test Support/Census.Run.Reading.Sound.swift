#if Store && Rules
    import Cardinal
    public import Census
    import Tagged

    extension Census.Run.Reading {
        /// The kind packages of ``Census/Run/Reading/sound``.
        public enum Sound {}
    }

    extension Census.Run.Reading.Sound {
        /// The kind packages of ``Census/Run/Reading/sound`` and where each stands: none can fold.
        public static var kinds: [Census.Kind] { kinds(in: .organizations) }

        /// The kind packages of ``Census/Run/Reading/sound(in:)`` and where each stands, by package in the order of their bytes.
        public static func kinds(in form: Census.Laws.Form) -> [Census.Kind] {
            let kinds: [Census.Kind] = [
                .init(package: form.package(.compositions, "eta-theta"), parent: form.package(.atoms, "eta"), standing: .layer),
                .init(package: form.package(.molecules, "alpha-beta"), parent: form.package(.atoms, "alpha"), standing: .cycle),
            ]
            switch form {
            case .organizations: return kinds
            case .one, .both: return kinds.reversed()
            }
        }

    }
#endif
