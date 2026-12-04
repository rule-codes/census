#if SQL
    import Census
    import JSON

    extension Census {
        /// How a row holds what is not one value. A list is a JSON array of strings, which both engines store as text
        /// and which reads back whatever its items hold: a comma, a newline, a bracket.
        enum Stored {}
    }

    extension Census.Stored {
        /// `list` as the text of a JSON array.
        static func list(_ list: [Swift.String]) -> Swift.String {
            JSON.array(list.map { JSON.string($0) }).serialize()
        }
    }
#endif
