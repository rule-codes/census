#if Inventory
    public import Census

    extension Census.Sweep {
        public enum Failure<Written: Swift.Error>: Swift.Error {
            case document(Census.Inventory.Error)
            case part(Written)
        }
    }
#endif
