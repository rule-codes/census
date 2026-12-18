import Census
@testable import Census_Server
import File_System
import File_System_Test_Support
import Testing

@Suite struct `Census.Server.CLI.Record Tests` {
    @Test func `a sweep whose results the record would lose fails and writes no record`() async throws {
        try await File.Directory.temporary { scratch in
            let work = "\(scratch.path.string)/work"
            let sweeps = "\(scratch.path.string)/sweeps"
            _ = try Census.Server.CLI.directory(work, option: "--work", creating: true)
            _ = try Census.Server.CLI.directory(sweeps, option: "--sweeps", creating: true)
            let files = [
                "plan.json": #"{"parts": [{"id": "linux-1", "tested": ["alpha"], "members": ["alpha"], "files": 1}]}"#,
                "heads.json": #"[{"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a"}]"#,
                "results-linux-1.jsonl": #"{"name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "green", "detail": "", "part": "linux-1"}"#,
            ]
            for (name, text) in files {
                try await Census.Server.CLI.Read.write(Swift.Array(text.utf8), to: "\(work)/\(name)")
            }
            var record = Census.Server.CLI.Record(
                platform: "linux",
                work: work,
                sweeps: sweeps,
                run: "invented",
                started: "2026-01-02T03:00:00Z"
            )
            await #expect(throws: (any Swift.Error).self) { try await record.run() }
            #expect(Census.Server.CLI.Record.names(in: "\(sweeps)/records/linux").isEmpty)
            #expect(Census.Server.CLI.Record.names(in: "\(sweeps)/state").isEmpty)
        }
    }
}
