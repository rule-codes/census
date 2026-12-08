#if Inventory
    public import Census
    import Tagged

    extension Census.Inventory {
        public enum Error: Swift.Error, Hashable, Sendable {
            /// The table's file could not be read.
            case unreadable(Table, Swift.String)
            /// The table's file could not be written.
            case unwritable(Table, Swift.String)
            /// The document is no JSON object that states its reader's version.
            case document(Swift.String)
            /// The table is not a JSON array of objects.
            case malformed(Table, Swift.String)
            /// A row lacks a column, or holds another kind of value there. Rows count from 0.
            case column(Table, row: Int, Swift.String)
            /// A row names a package or a repository that its own table does not hold.
            case orphan(Table, row: Int, Swift.String)
            /// The record of a sweep is none: no JSON object, a platform this census does not know, or no run or no time
            /// it finished.
            case sweep(Swift.String)
            /// The record of a harness run is none: no JSON object, no tool or run, or no time it started.
            case harness(Swift.String)
            /// The listing of where repositories are held is none: no JSON object, no owners or time, a placement whose
            /// visibility or class this census does not know, or one of an owner it does not name.
            case placement(Swift.String)
        }
    }
#endif
