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
        /// depends on a private one. Each states the class the fleet reads it with.
        public static var placements: [Census.Placement] {
            func stated(_ words: String) -> Census.Repository.Class? {
                Census.Run.Reading.sound.revisions.first { $0.revision.repository.id.underlying == Census.Laws.slug(words).description }?.class
            }
            return ["alpha", "alpha-beta", "gamma", "eta", "mu", "eta-theta"].map { words -> Census.Placement in
                Census.Placement(repository: Census.Laws.slug(words), visibility: .public, archived: false, statement: .init(class: stated(words)))
            }
        }
    }
#endif
