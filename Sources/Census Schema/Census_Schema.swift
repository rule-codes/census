public import ISO_9075_Call_Level_Interface
public import SQL_Migrations
import SQL

/// The census schema: one migrator, one migration per version. It names no row type, so a shipped migration never
/// changes when a row does.
public enum Census_Schema {}

extension Census_Schema {
    /// The migrator for any database: every version, in order.
    public static func migrator<Database: ISO.`9075`.Database>(
        for database: Database.Type = Database.self
    ) -> Migrator<Database> {
        var migrator = Migrator<Database>()
        migrator.register("Census 1") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
            // The statements run here, where the connection is named: the version file holds statements alone, so
            // what Migrations.lock locks changes only when the schema does.
            for statement in Census_Schema.Version1.statements {
                _ = try connection.execute(statement.query)
            }
        }
        migrator.register("Census 2") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
            for statement in Census_Schema.Version2.statements {
                _ = try connection.execute(statement.query)
            }
        }
        return migrator
    }
}
