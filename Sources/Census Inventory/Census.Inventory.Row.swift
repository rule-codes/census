#if Inventory
    import Cardinal
    import Census
    import Git
    import JSON
    import Path
    import Tagged
    import Text

    extension Census.Inventory {
        struct Row {
            let table: Table
            let index: Int
            let json: JSON
        }
    }

    extension Census.Inventory.Row {
        func string(_ column: Swift.String) throws(Census.Inventory.Error) -> Swift.String {
            try Self.string(of: self, column)
        }

        static func string(of row: Self, _ column: Swift.String) throws(Census.Inventory.Error) -> Swift.String {
            guard let value = Swift.String(Optional(row.json[column])) else { throw .column(row.table, row: row.index, column) }
            return value
        }

        func int(_ column: Swift.String) throws(Census.Inventory.Error) -> Int {
            try Self.int(of: self, column)
        }

        static func int(of row: Self, _ column: Swift.String) throws(Census.Inventory.Error) -> Int {
            guard let value = Int(row.json[column]) else { throw .column(row.table, row: row.index, column) }
            return value
        }

        func bool(_ column: Swift.String) throws(Census.Inventory.Error) -> Bool {
            try Self.bool(of: self, column)
        }

        static func bool(of row: Self, _ column: Swift.String) throws(Census.Inventory.Error) -> Bool {
            guard let value = Bool(row.json[column]) else { throw .column(row.table, row: row.index, column) }
            return value
        }
    }

    extension Census.Inventory.Row {
        func cardinal(_ column: Swift.String) throws(Census.Inventory.Error) -> Cardinal {
            try Self.cardinal(of: self, column)
        }

        static func cardinal(of row: Self, _ column: Swift.String) throws(Census.Inventory.Error) -> Cardinal {
            guard let value = UInt(exactly: try row.int(column)) else { throw .column(row.table, row: row.index, column) }
            return Cardinal(value)
        }

        func path(_ column: Swift.String) throws(Census.Inventory.Error) -> Path {
            try Self.path(of: self, column)
        }

        static func path(of row: Self, _ column: Swift.String) throws(Census.Inventory.Error) -> Path {
            let text = try row.string(column)
            do throws(Path.Error) {
                return try Path(validating: text)
            } catch {
                throw .column(row.table, row: row.index, column)
            }
        }

        func commit(_ column: Swift.String) throws(Census.Inventory.Error) -> Git.Object.ID {
            try Self.commit(of: self, column)
        }

        static func commit(of row: Self, _ column: Swift.String) throws(Census.Inventory.Error) -> Git.Object.ID {
            guard let value = Git.Object.ID(rawValue: try row.string(column)) else { throw .column(row.table, row: row.index, column) }
            return value
        }
    }

    extension Census.Inventory.Tables {
        func rows(_ table: Census.Inventory.Table) -> [Census.Inventory.Row] {
            Self.rows(in: self, table)
        }

        static func rows(in tables: Self, _ table: Census.Inventory.Table) -> [Census.Inventory.Row] {
            (tables.rows[table] ?? []).enumerated().map { .init(table: table, index: $0.offset, json: $0.element) }
        }
    }

    extension Census.Inventory.Row {
        func names(_ column: Swift.String) throws(Census.Inventory.Error) -> [Swift.String] {
            try Self.names(of: self, column)
        }

        static func names(of row: Self, _ column: Swift.String) throws(Census.Inventory.Error) -> [Swift.String] {
            try row.string(column).split(separator: ",").map(Swift.String.init)
        }

        func types(_ column: Swift.String, separator: Swift.String = ",") throws(Census.Inventory.Error) -> [Swift.String] {
            try Self.types(of: self, column, separator: separator)
        }

        static func types(of row: Self, _ column: Swift.String, separator: Swift.String) throws(Census.Inventory.Error) -> [Swift.String] {
            Self.types(try row.string(column), separator: separator)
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

        func word<Word: RawRepresentable<Swift.String>>(_ column: Swift.String, as: Word.Type = Word.self) throws(Census.Inventory.Error) -> Word {
            try Self.word(of: self, column, as: Word.self)
        }

        static func word<Word: RawRepresentable<Swift.String>>(
            of row: Self,
            _ column: Swift.String,
            as: Word.Type
        ) throws(Census.Inventory.Error) -> Word {
            guard let word = Word(rawValue: try row.string(column)) else { throw .column(row.table, row: row.index, column) }
            return word
        }

        func line(_ column: Swift.String) throws(Census.Inventory.Error) -> Text.Line.Number {
            try Self.line(of: self, column)
        }

        static func line(of row: Self, _ column: Swift.String) throws(Census.Inventory.Error) -> Text.Line.Number {
            guard let line = Text.Line.Number(exactly: try row.int(column)) else { throw .column(row.table, row: row.index, column) }
            return line
        }

        func declared(_ column: Swift.String) throws(Census.Inventory.Error) -> Census.Declaration.Path {
            try Self.declared(of: self, column)
        }

        static func declared(of row: Self, _ column: Swift.String) throws(Census.Inventory.Error) -> Census.Declaration.Path {
            .init(dotted: try row.string(column))
        }
    }
#endif
