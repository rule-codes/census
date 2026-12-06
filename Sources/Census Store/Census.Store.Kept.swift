#if Store
    public import Census

    extension Census.Store {
        /// How many days the results of a sweep are kept, and its jobs and the days of its results, counted back from
        /// the latest sweep recorded (census#8).
        public enum Kept {}
    }

    extension Census.Store.Kept {
        /// The days a result is kept.
        public static var results: Int64 { 14 }
        /// The days a sweep's jobs and the days of its results are kept.
        public static var summaries: Int64 { 90 }
    }
#endif
