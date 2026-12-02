public import Census
public import JSON

/// The JSON copies of the census's pages: each a list of the rows its command prints, under one name.
extension JSON {
    /// A work list: `{"items": [...]}`, each item as `census worklist` prints it.
    public init(_ worklist: Census.Worklist) {
        self = .object([("items", .array(worklist.items.map(JSON.init)))])
    }

    /// Findings: `{"findings": [...]}`, each as `census findings` prints it.
    public init(findings: [Census.Finding]) {
        self = .object([("findings", .array(findings.map(JSON.init)))])
    }

    /// Runs, oldest first: `{"runs": [...]}`, each as `census runs` prints it.
    public init(runs: [Census.Run]) {
        self = .object([("runs", .array(runs.map(JSON.init)))])
    }
}
