import Census
import Testing

@Suite struct `Census.Repository.Statement Tests` {
    @Test func `the latest of tags is the newest major.minor.patch, without a leading v, pre-releases and other names skipped`() {
        #expect(Census.Repository.Statement.latest(of: ["v1.2.0", "1.10.0", "1.9.3", "2.0.0-beta.1", "latest"]) == "1.10.0")
        #expect(Census.Repository.Statement.latest(of: ["1.9.3", "v1.10.0"]) == "1.10.0")
        #expect(Census.Repository.Statement.latest(of: ["latest", "1.2", "2.0.0-rc.1"]) == nil)
        #expect(Census.Repository.Statement.latest(of: []) == nil)
    }
}
