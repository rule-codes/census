#if Store
    public import Census

    extension Census.Store {
        public enum Kept {}
    }

    extension Census.Store.Kept {
        public static var results: Int64 { 14 }
        public static var summaries: Int64 { 90 }
    }
#endif
