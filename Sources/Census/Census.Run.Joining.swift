extension Census.Run {
    /// Whether a reading stored in parts joins the latest run: one reading sent in parts is one run.
    public enum Joining: Hashable, Sendable {
        /// It joins the latest run when that run is of the same reading and none is stored after it.
        case latest
        /// It is stored as a new run.
        case never
    }
}
