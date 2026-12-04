#if Store && Rules
    import Census

    extension Census.Laws {
        /// The error a law's own write throws, to see the transaction roll back on it.
        struct Refusal: Swift.Error, Equatable {}
    }
#endif
