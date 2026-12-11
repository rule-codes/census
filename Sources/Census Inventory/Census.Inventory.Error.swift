#if Inventory
    public import Census
    import Tagged

    extension Census.Inventory {
        // UNFROZEN: The inventory's errors; gains a case for each new failure.
        public enum Error: Swift.Error, Hashable, Sendable {
            case unreadable(Table, Swift.String)
            case unwritable(Table, Swift.String)
            case document(Swift.String)
            case malformed(Table, Swift.String)
            case column(Table, row: Int, Swift.String)
            case orphan(Table, row: Int, Swift.String)
            case sweep(Swift.String)
            case harness(Swift.String)
            case interface(Swift.String)
            case report(Swift.String)
            case placement(Swift.String)
        }
    }
#endif
