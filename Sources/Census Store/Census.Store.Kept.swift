#if Store
    public import Cardinal
    public import Census

    extension Census.Store {
        public enum Kept {}
    }

    extension Census.Store.Kept {
        public static var sweeps: Cardinal { 10 }
        public static var summaries: Int64 { 90 }
    }
#endif
