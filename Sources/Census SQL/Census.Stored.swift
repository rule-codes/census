#if SQL
    import Census
    import JSON

    extension Census {
        enum Stored {}
    }

    extension Census.Stored {
        static func list(_ list: [Swift.String]) -> Swift.String {
            JSON.array(list.map { JSON.string($0) }).serialize()
        }
    }
#endif
