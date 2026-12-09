#if Schema
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import SQL_Migrations

    /// The census schema: one migrator, one migration per version. It names no row type, so a shipped migration never
    /// changes when a row does.
    public enum Census_Schema {}

    extension Census_Schema {
        /// The migrator for any database: every version, in order.
        public static func migrator<Database: ISO.`9075`.Database>(
            for database: Database.Type = Database.self
        ) -> SQL.Migrator<Database> {
            var migrator = SQL.Migrator<Database>()
            migrator.register("Census 1") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                // WHY: statements run where the connection is named, so Migrations.lock changes only with the schema.
                for statement in Census_Schema.Version1.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 2") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version2.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 3") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version3.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 4") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version4.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 5") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version5.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 6") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version6.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 7") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version7.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 8") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version8.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 9") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version9.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 10") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version10.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 11") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version11.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 12") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version12.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 13") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version13.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 14") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version14.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            migrator.register("Census 15") { (connection: borrowing Database.Connection) throws(ISO.`9075`.Error) in
                for statement in Census_Schema.Version15.statements {
                    _ = try connection.execute(statement.query)
                }
            }
            return migrator
        }
    }
#endif
