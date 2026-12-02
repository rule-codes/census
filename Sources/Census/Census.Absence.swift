extension Census {
    /// Why a client's question has no answer: what it names is not held, or the store could not be read.
    public enum Absence: Swift.Error, Swift.Sendable, Swift.Equatable {
        /// The run or the repository asked is not held, or is not public.
        case notFound
        /// The store could not be read just now.
        case unreadable
    }
}
