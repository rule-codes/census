#if HTML
    public import Census

    extension Census.HTML {
        /// One row of a table, as text, with the address its first linked cell goes to.
        public struct Row: Swift.Sendable {
            let cells: [Swift.String]
            let link: (cell: Swift.Int, address: Swift.String)?
        }
    }
#endif
