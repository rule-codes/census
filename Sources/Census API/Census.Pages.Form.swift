#if IETF_RFC_9110
    public import Census

    extension Census.Pages {
        public enum Form: Swift.Hashable, Swift.Sendable {
            case page
            case json
        }
    }
#endif
