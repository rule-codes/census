#if Inventory
    import Census
    import JSON

    extension Census.Inventory {
        /// One value of a flat row, as a table's file holds it.
        enum Field: Hashable {
            case text(Swift.String)
            case number(Int)
            case flag(Bool)
            /// Words, as a list.
            case list([Swift.String])
            /// A value the row does not have.
            case absent
        }
    }

    extension Census.Inventory.Field {
        /// A word of a closed vocabulary, as a flat row spells it: a kind, an access level, a position.
        init(word: some RawRepresentable<Swift.String>) {
            self = .text(word.rawValue)
        }

        /// A word that may be absent: an empty column.
        init(word: (some RawRepresentable<Swift.String>)?) {
            self = .text(word?.rawValue ?? "")
        }
    }

    extension JSON {
        /// A flat row as the JSON object its table's file holds: the columns in the order given.
        init(_ columns: [(Swift.String, Census.Inventory.Field)]) {
            self = .object(columns.map { column, field in (column, field.json) })
        }
    }

    extension Census.Inventory.Field {
        /// The JSON value of the field.
        var json: JSON {
            switch self {
            case .text(let value): .string(value)
            case .number(let value): .number(value)
            case .flag(let value): .bool(value)
            case .list(let values): .array(values.map(JSON.string))
            case .absent: JSON.null
            }
        }
    }
#endif
