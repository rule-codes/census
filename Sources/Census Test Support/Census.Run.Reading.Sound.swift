#if Store && Rules
    import Cardinal
    public import Census
    import GitHub
    import Tagged

    extension Census.Run.Reading {
        /// The kind packages of ``Census/Run/Reading/sound``.
        public enum Sound {}
    }

    extension Census.Run.Reading.Sound {
        /// The kind packages of ``Census/Run/Reading/sound`` and where each stands, by package in the order of their
        /// bytes: none can fold.
        public static var kinds: [Census.Kind] {
            [
                .init(package: Census.Laws.package("alpha-beta"), parent: Census.Laws.package("alpha"), standing: .cycle),
                .init(package: Census.Laws.package("eta-theta"), parent: Census.Laws.package("eta"), standing: .class),
            ]
        }

        /// Where the repositories of ``Census/Run/Reading/sound`` are held: every library public, so no package
        /// depends on a private one.
        public static var placements: [Census.Placement] {
            ["alpha", "alpha-beta", "gamma", "eta", "mu", "eta-theta"].map { words in
                .init(repository: Census.Laws.slug(words), visibility: .public, archived: false, class: .atom)
            }
        }
    }
#endif
