#if HTML
    public import Census

    extension Census.HTML {
        public struct Row: Swift.Sendable {
            let cells: [Swift.String]
            let link: (cell: Swift.Int, address: Swift.String)?
        }
    }
#endif
