import Census
import Census_Inventory
import Census_Server
import JSON
import Testing

@Suite struct `Census.Server.CLI.Report Tests` {
    @Test func `a record holds each JSON line as printed, and census reads it back`() throws {
        let lines = """
            {"module": "Box", "symbol": "Box.flatten()", "kind": "method", "word": "flatten", "state": "unused", "dependents": []}
            warning: not a JSON line
            {"package": "box", "dependents": [], "symbols": 1, "unused symbols": 1, "names": 1, "unused names": 1}
            """
        let record = Census.Server.CLI.Report.record(
            lines,
            repository: "rule-codes/box",
            head: "000000000000000000000000000000000000000a",
            platform: "linux",
            run: "https://invented.example/runs/1",
            started: "2026-01-02T04:05:06Z"
        )
        #expect(record["lines"].array?.count == 2)
        let unused = try Census.Unused(parsing: Array(record.serialize().utf8))
        #expect(unused.repository == "rule-codes/box")
        #expect(unused.unused.map(\.name) == ["Box.flatten()"])
    }
}
