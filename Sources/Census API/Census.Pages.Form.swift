#if IETF_RFC_9110
    public import Census

    extension Census.Pages {
        /// How a page is served: as the page people read, or as its JSON copy for agents and scripts.
        public enum Form: Swift.Hashable, Swift.Sendable {
            case page
            case json
        }
    }
#endif
