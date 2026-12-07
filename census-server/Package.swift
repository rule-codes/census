// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "census-server",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Census Server", targets: ["Census Server"]),
        .executable(name: "census", targets: ["census-server"]),
    ],
    dependencies: [
        .package(
            name: "census",
            path: "..",
            traits: ["Store", "Rules", "Inventory", "Reader", "ISO_9075", "IETF_RFC_9110", "HTML", "Site", "MCP", "Refresh"]
        ),
        .package(url: "https://github.com/rule-codes/postgresql", branch: "main", traits: ["PostgresNIO"]),
        .package(url: "https://github.com/rule-codes/sqlite", branch: "main"),
        .package(url: "https://github.com/rule-codes/command", branch: "main"),
        .package(url: "https://github.com/rule-codes/console", branch: "main"),
        .package(url: "https://github.com/rule-codes/environment", branch: "main"),
        .package(url: "https://github.com/rule-codes/kernel", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9945", branch: "main"),
        .package(url: "https://github.com/rule-codes/thread", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main", traits: ["Threads"]),
        .package(url: "https://github.com/rule-codes/json", branch: "main"),
        .package(url: "https://github.com/rule-codes/git", branch: "main"),
        .package(url: "https://github.com/rule-codes/sql", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9075", branch: "main"),
        .package(url: "https://github.com/rule-codes/async", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/path", branch: "main"),
        .package(url: "https://github.com/rule-codes/github", branch: "main", traits: ["HTTPClient"]),
        .package(url: "https://github.com/rule-codes/http-client", branch: "main", traits: ["AsyncHTTPClient"]),
        .package(url: "https://github.com/rule-codes/process", branch: "main"),
        .package(url: "https://github.com/rule-codes/tagged", branch: "main"),
        .package(url: "https://github.com/rule-codes/time", branch: "main"),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/calendar", branch: "main"),
        .package(url: "https://github.com/rule-codes/http-router", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-3339", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-3986", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-9110", branch: "main"),
    ],
    targets: [
        // The composition: it opens the store on the database a command names, runs the migrator, and wires the
        // reader and the rules to it. Every command of `census` is declared here, so a test can parse and run one.
        .target(
            name: "Census Server",
            dependencies: [
                .product(name: "Census", package: "census"),
                .product(name: "Census Store", package: "census"),
                .product(name: "Census Rules", package: "census"),
                .product(name: "Census Reader", package: "census"),
                .product(name: "Census Inventory", package: "census"),
                .product(name: "Census Refresh", package: "census"),
                .product(name: "PostgreSQL", package: "postgresql"),
                .product(name: "SQLite", package: "sqlite"),
                .product(name: "Command", package: "command"),
                .product(name: "Console", package: "console"),
                .product(name: "Environment", package: "environment"),
                .product(name: "Kernel Core", package: "kernel"),
                .product(name: "ISO 9945 Kernel Time", package: "iso-9945"),
                .product(name: "Thread", package: "thread"),
                .product(name: "File System", package: "file-system"),
                .product(name: "JSON", package: "json"),
                .product(name: "SQL", package: "sql"),
                .product(name: "SQL Migrations", package: "sql"),
                .product(name: "ISO 9075 Call-Level Interface", package: "iso-9075"),
                .product(name: "Async Fanout", package: "async"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Path", package: "path"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Time", package: "time"),
                .product(name: "Git", package: "git"),
                .product(name: "GitHub", package: "github"),
                .product(name: "GitHub HTTP Client", package: "github"),
                .product(name: "HTTP Client", package: "http-client"),
                .product(name: "HTTP Client Network", package: "http-client"),
                .product(name: "Process", package: "process"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Calendar Gregorian", package: "calendar"),
                .product(name: "HTTP", package: "http-router"),
                .product(name: "IETF RFC 3339", package: "ietf-rfc-3339"),
                .product(name: "IETF RFC 3986", package: "ietf-rfc-3986"),
                .product(name: "IETF RFC 9110", package: "ietf-rfc-9110"),
            ]
        ),
        .executableTarget(
            name: "census-server",
            dependencies: [
                .target(name: "Census Server"),
                .product(name: "Command", package: "command"),
            ]
        ),
        .testTarget(
            name: "Census Server Tests",
            dependencies: [
                .target(name: "Census Server"),
                .product(name: "Census", package: "census"),
                .product(name: "Census Store", package: "census"),
                .product(name: "Census Rules", package: "census"),
                .product(name: "Census Test Support", package: "census"),
                .product(name: "Census Schema", package: "census"),
                .product(name: "SQL", package: "sql"),
                .product(name: "SQL Macros", package: "sql"),
                .product(name: "SQL Migrations", package: "sql"),
                .product(name: "PostgreSQL", package: "postgresql"),
                .product(name: "PostgreSQL Test Support", package: "postgresql"),
                .product(name: "SQLite", package: "sqlite"),
                .product(name: "Command", package: "command"),
                .product(name: "Environment", package: "environment"),
                .product(name: "File System", package: "file-system"),
                .product(name: "File System Test Support", package: "file-system"),
                .product(name: "Git", package: "git"),
                .product(name: "JSON", package: "json"),
                .product(name: "ISO 9075 Call-Level Interface", package: "iso-9075"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Path", package: "path"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Time", package: "time"),
                .product(name: "GitHub", package: "github"),
            ],
            exclude: ["__Snapshots__"]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
