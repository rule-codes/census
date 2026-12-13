#if Store && Rules
    import Cardinal
    public import Census
    import GitHub
    import Tagged

    extension Census.Run.Reading {
        public enum Sound {}
    }

    extension Census.Run.Reading.Sound {
        public static var kinds: [Census.Kind] {
            [
                .init(package: Census.Laws.package("alpha-beta"), parent: Census.Laws.package("alpha"), standing: .cycle),
                .init(package: Census.Laws.package("eta-theta"), parent: Census.Laws.package("eta"), standing: .class),
            ]
        }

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
