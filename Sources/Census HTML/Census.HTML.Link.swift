#if HTML
    public import Census

    extension Census.HTML {
        /// A link: where it goes and what it says.
        public struct Link: Swift.Sendable {
            let address: Swift.String
            let label: Swift.String
        }
    }
#endif
