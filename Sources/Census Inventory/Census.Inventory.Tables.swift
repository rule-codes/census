public import Census
public import File_System
import JSON
import Tagged

extension Census.Inventory {
    /// The rows of each table, parsed and not yet read as facts.
    public struct Tables: Sendable {
        var rows: [Table: [JSON]]

        init(rows: [Table: [JSON]]) {
            self.rows = rows
        }
    }
}

extension Census.Inventory.Tables {
    /// The tables from their JSON text. A table left out has no rows.
    public init(text: [Census.Inventory.Table: Swift.String]) throws(Census.Inventory.Error) {
        rows = [:]
        for (table, text) in text {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(text)
            } catch {
                throw .malformed(table, "\(error)")
            }
            rows[table] = try Self.rows(of: document, in: table)
        }
    }

    /// The tables in `directory`, each read whole from `<table>.json`. This blocks on the file system.
    public init(directory: File.Path) throws(Census.Inventory.Error) {
        rows = [:]
        for table in Census.Inventory.Table.allCases {
            let file: File.Path
            do throws(File.Path.Error) {
                file = try File.Path(validating: "\(directory.string)/\(table.rawValue).json")
            } catch {
                throw .unreadable(table, "\(error)")
            }
            let bytes: [Byte]
            do throws(File.System.Read.Full.Error) {
                bytes = try File(file).read.bytes()
            } catch {
                throw .unreadable(table, "\(error)")
            }
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(bytes)
            } catch {
                throw .malformed(table, "\(error)")
            }
            rows[table] = try Self.rows(of: document, in: table)
        }
    }

    /// A table's file: `[`, one object per line, `]`, so `sqlite3` reads it with `json_each(readfile(…))` and a diff
    /// stays readable.
    public func bytes(of table: Census.Inventory.Table) -> [Swift.UInt8] {
        var bytes: [Swift.UInt8] = [0x5B]
        for (offset, row) in (rows[table] ?? []).enumerated() {
            bytes.append(contentsOf: offset == 0 ? [0x0A] : [0x2C, 0x0A])
            bytes.append(contentsOf: row.serialize(as: [Swift.UInt8].self))
        }
        bytes.append(contentsOf: [0x0A, 0x5D, 0x0A])
        return bytes
    }

    /// Writes every table into `directory` as `<table>.json`. This blocks on the file system.
    public func write(into directory: Swift.String) throws(Census.Inventory.Error) {
        for table in Census.Inventory.Table.allCases {
            let file: File
            let path = "\(directory)/\(table.rawValue).json"
            do throws(File.Path.Error) {
                file = File(try File.Path(path))
            } catch {
                throw .unwritable(table, "\(error)")
            }
            do throws(File.System.Write.Atomic.Error) {
                try file.write.atomic(contentsOf: bytes(of: table).lazy.map { Byte(bitPattern: $0) })
            } catch {
                throw .unwritable(table, "\(error)")
            }
        }
    }

    static func rows(of document: JSON, in table: Census.Inventory.Table) throws(Census.Inventory.Error) -> [JSON] {
        guard let rows = document.array else { throw .malformed(table, "not an array") }
        return rows
    }
}
