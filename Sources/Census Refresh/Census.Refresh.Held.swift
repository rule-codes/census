#if Refresh
    public import Census
    public import JSON
    public import Tagged

    extension Census.Refresh {
        public struct Held: Swift.Hashable, Swift.Sendable {
            public let reader: Census.Revision.Facts.Version
            public let heads: [Census.Repository.ID: Swift.String]

            public init(reader: Census.Revision.Facts.Version, heads: [Census.Repository.ID: Swift.String]) {
                self.reader = reader
                self.heads = heads
            }
        }
    }

    extension Census.Refresh.Held {
        public static func moved(among pushed: [Census.Repository.ID: Swift.String], beyond held: Self) -> [Census.Repository.ID] {
            var known: [Swift.String: Swift.String] = [:]
            for (repository, head) in held.heads { known[repository.underlying.lowercased()] = head }
            return
                pushed
                .filter { known[$0.key.underlying.lowercased()] != $0.value }
                .map(\.key)
                .sorted { $0.underlying < $1.underlying }
        }

        public init?(parsing bytes: [Swift.UInt8]) {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
            } catch {
                return nil
            }
            guard let reader = Swift.Int(document["reader"]), let stated = document["heads"].object else { return nil }
            var heads: [Census.Repository.ID: Swift.String] = [:]
            for (repository, head) in stated {
                guard let commit = Swift.String(Swift.Optional(head)) else { return nil }
                heads[Census.Repository.ID(repository)] = commit
            }
            self.init(reader: .init(reader), heads: heads)
        }

        public static func heads(parsing bytes: [Swift.UInt8]) -> [Census.Repository.ID: Swift.String]? {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
            } catch {
                return nil
            }
            guard let stated = document.object else { return nil }
            var heads: [Census.Repository.ID: Swift.String] = [:]
            for (repository, head) in stated {
                guard let commit = Swift.String(Swift.Optional(head)) else { return nil }
                heads[Census.Repository.ID(repository)] = commit
            }
            return heads
        }
    }

    extension JSON {
        public init(_ held: Census.Refresh.Held) {
            self = .object([
                ("reader", .number(held.reader.underlying)),
                ("heads", .object(held.heads.sorted { $0.key.underlying < $1.key.underlying }.map { ($0.key.underlying, .string($0.value)) })),
            ])
        }
    }
#endif
