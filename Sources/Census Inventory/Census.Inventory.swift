#if Inventory
    public import Census
    import Tagged

    extension Census {
        /// A reading as sixteen JSON tables, each an array of flat objects: the format a reading is exported to and
        /// imported from.
        public enum Inventory {}
    }
#endif
