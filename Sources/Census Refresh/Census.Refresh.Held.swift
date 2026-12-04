#if Refresh
    public import Census
    public import JSON
    public import Tagged

    extension Census.Refresh {
        /// What a census holds of the fleet now: its reader's version, and the head of each repository its latest run
        /// read with that version. A reader compares the fleet's pushed heads with it and reads only what differs.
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
        /// The repositories of `pushed`, each with the head pushed now, that this census does not hold at that head,
        /// sorted. Names are compared as GitHub compares them. Reading these and sending them makes the answer empty.
        public static func moved(among pushed: [Census.Repository.ID: Swift.String], beyond held: Self) -> [Census.Repository.ID] {
            var known: [Swift.String: Swift.String] = [:]
            for (repository, head) in held.heads { known[repository.underlying.lowercased()] = head }
            return
                pushed
                .filter { known[$0.key.underlying.lowercased()] != $0.value }
                .map(\.key)
                .sorted { $0.underlying < $1.underlying }
        }

        /// What `bytes` state: `{"reader": 3, "heads": {"owner/name": "<commit>"}}`; nil when they state no such thing.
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

        /// The heads `bytes` state alone: `{"owner/name": "<commit>"}`, as a listing of the fleet writes them.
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
        /// What a census holds, as its reader fetches it.
        public init(_ held: Census.Refresh.Held) {
            self = .object([
                ("reader", .number(held.reader.underlying)),
                ("heads", .object(held.heads.sorted { $0.key.underlying < $1.key.underlying }.map { ($0.key.underlying, .string($0.value)) })),
            ])
        }
    }
#endif
