#if IETF_RFC_9110
    public import Cardinal
    public import Census
    public import GitHub
    public import Optic_Case_Macro

    extension Census.Pages {
        // UNFROZEN: The pages people read; gains a case for each new page.
        @Prisms
        @Folds
        @Cases
        public enum Page: Swift.Hashable, Swift.Sendable {
            case worklist(Census.Run.ID?)
            case repository(Census.Repository.ID, Census.Run.ID?)
            case findings(Census.Run.ID?, Census.Rule?)
            case runs
            case checks(Census.Repository.ID?, Census.Check.Kind?, Census.Check.State?)
            case lint(Census.Repository.ID?, Census.Lint.Tool?)
            case rules(Census.Repository.ID?, Census.Lint.Tool?, Swift.String?)
            case sweeps(Census.Check.Kind?, Census.Sweep.ID?, Cardinal?)
            case harness(Census.Repository.ID?, Swift.String?)
            case loosenings(Census.Repository.ID?)
            case traits(Census.Repository.ID, Census.Run.ID?)
            case burden(Census.Repository.ID?, Census.Run.ID?)
            case counts(Census.Repository.ID?)
            case ready(Census.Repository.ID?)
            case results(Census.Repository.ID, Census.Check.Kind?, Cardinal?)
            case days(Census.Repository.ID, Census.Check.Kind?)
            case placement(GitHub.Owner.Login?)
            case thinning(Census.Run.ID?, Census.Repository.ID?)
            case shapes(Census.Run.ID?, Census.Repository.ID?)
            case locks(Census.Run.ID?, Census.Repository.ID?)
            case namesakes(Census.Run.ID?, Census.Repository.ID?)
            case settled(Census.Run.ID?, Census.Repository.ID?)
            case roles(Census.Run.ID?, Swift.String?)
            case catalogue(Census.Repository.Class?, Swift.String?, Shown)
            case entry(Census.Repository.ID)
            case status
            case interface(Census.Repository.ID)
            case coverage(Census.Repository.ID)
            case conformances(Census.Repository.ID)
            case unused(Census.Repository.ID)
        }
    }
#endif
