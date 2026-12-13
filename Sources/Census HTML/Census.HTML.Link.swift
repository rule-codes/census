#if HTML
    public import Census

    extension Census.HTML {
        public struct Link: Swift.Sendable {
            let address: Swift.String
            let label: Swift.String
        }
    }
#endif
