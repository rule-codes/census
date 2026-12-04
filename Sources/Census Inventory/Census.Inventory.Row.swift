#if Inventory
    import Cardinal
    import Census
    import Git
    import JSON
    import Path
    import Tagged
    import Text

    extension Census.Inventory {
        /// One row of a table, read strictly: a column that is absent or of another kind is an error, never a default.
        struct Row {
            let table: Table
            let index: Int
            let json: JSON
        }
    }

    extension Census.Inventory.Row {
        func string(_ column: Swift.String) throws(Census.Inventory.Error) -> Swift.String {
            guard let value = Swift.String(Optional(json[column])) else { throw .column(table, row: index, column) }
            return value
        }

        func int(_ column: Swift.String) throws(Census.Inventory.Error) -> Int {
            guard let value = Int(json[column]) else { throw .column(table, row: index, column) }
            return value
        }

        func bool(_ column: Swift.String) throws(Census.Inventory.Error) -> Bool {
            guard let value = Bool(json[column]) else { throw .column(table, row: index, column) }
            return value
        }
    }

    extension Census.Inventory.Row {
        func cardinal(_ column: Swift.String) throws(Census.Inventory.Error) -> Cardinal {
            guard let value = UInt(exactly: try int(column)) else { throw .column(table, row: index, column) }
            return Cardinal(value)
        }

        func path(_ column: Swift.String) throws(Census.Inventory.Error) -> Path {
            let text = try string(column)
            do throws(Path.Error) {
                return try Path(validating: text)
            } catch {
                throw .column(table, row: index, column)
            }
        }

        func commit(_ column: Swift.String) throws(Census.Inventory.Error) -> Git.Object.ID {
            guard let value = Git.Object.ID(rawValue: try string(column)) else { throw .column(table, row: index, column) }
            return value
        }
    }

    extension Census.Inventory.Tables {
        func rows(_ table: Census.Inventory.Table) -> [Census.Inventory.Row] {
            (rows[table] ?? []).enumerated().map { .init(table: table, index: $0.offset, json: $0.element) }
        }
    }

    extension Census.Inventory.Row {
        /// A list of names a column holds joined by commas; an empty column holds none.
        func names(_ column: Swift.String) throws(Census.Inventory.Error) -> [Swift.String] {
            try string(column).split(separator: ",").map(Swift.String.init)
        }

        /// A list of types as written that a column holds joined by `separator`. A separator inside brackets belongs
        /// to a type: `[K: V], (A, B) -> C` holds two.
        func types(_ column: Swift.String, separator: Swift.String = ",") throws(Census.Inventory.Error) -> [Swift.String] {
            Self.types(try string(column), separator: separator)
        }

        static func types(_ text: Swift.String, separator: Swift.String) -> [Swift.String] {
            guard !text.isEmpty else { return [] }
            var parts: [Swift.String] = []
            var depth = 0
            var start = text.startIndex
            var index = text.startIndex
            var previous: Character?
            while index < text.endIndex {
                let character = text[index]
                switch character {
                case "(", "[", "<": depth += 1
                case ")", "]": depth -= 1
                case ">" where previous != "-": depth -= 1
                default: break
                }
                if depth == 0, text[index...].hasPrefix(separator) {
                    parts.append(Swift.String(text[start..<index]))
                    index = text.index(index, offsetBy: separator.count)
                    start = index
                    previous = nil
                    continue
                }
                previous = character
                index = text.index(after: index)
            }
            parts.append(Swift.String(text[start...]))
            return parts
        }

        /// A word of a closed vocabulary: a kind, an access level, a position. A word outside it is refused.
        func word<Word: RawRepresentable<Swift.String>>(_ column: Swift.String, as: Word.Type = Word.self) throws(Census.Inventory.Error) -> Word {
            guard let word = Word(rawValue: try string(column)) else { throw .column(table, row: index, column) }
            return word
        }

        func line(_ column: Swift.String) throws(Census.Inventory.Error) -> Text.Line.Number {
            guard let line = Text.Line.Number(exactly: try int(column)) else { throw .column(table, row: index, column) }
            return line
        }

        /// A declared path a column holds dotted. A flat row holds no more than the spelling.
        func declared(_ column: Swift.String) throws(Census.Inventory.Error) -> Census.Declaration.Path {
            .init(dotted: try string(column))
        }
    }
#endif
