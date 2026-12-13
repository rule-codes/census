#if Inventory
    import Census
    import JSON

    extension Census.Inventory {
        enum Field: Hashable {
            case text(Swift.String)
            case number(Int)
            case flag(Bool)
            case list([Swift.String])
            case absent
        }
    }

    extension Census.Inventory.Field {
        init(word: some RawRepresentable<Swift.String>) {
            self = .text(word.rawValue)
        }

        init(word: (some RawRepresentable<Swift.String>)?) {
            self = .text(word?.rawValue ?? "")
        }
    }

    extension JSON {
        init(_ columns: [(Swift.String, Census.Inventory.Field)]) {
            self = .object(columns.map { column, field in (column, field.json) })
        }
    }

    extension Census.Inventory.Field {
        var json: JSON { .init(field: self) }
    }

    extension JSON {
        init(field: Census.Inventory.Field) {
            self =
                switch field {
                case .text(let value): .string(value)
                case .number(let value): .number(value)
                case .flag(let value): .bool(value)
                case .list(let values): .array(values.map(JSON.string))
                case .absent: JSON.null
                }
        }
    }
#endif
