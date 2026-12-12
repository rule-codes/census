public import Census
import Environment
public import GitHub
import GitHub_HTTP_Client
public import HTTP
public import HTTP_Client
import HTTP_Router_Interface
import IETF_RFC_9110
import Process

extension Census.Server {
    /// The GitHub token a listing of organizations sends. It is held in memory alone: never printed, logged, stored
    /// or put in an error.
    public struct Token: Swift.Sendable {
        let value: Swift.String

        init(_ value: Swift.String) {
            self.value = value
        }
    }
}

extension Census.Server.Token {
    /// `GH_TOKEN` when it is set; otherwise what `gh auth token` prints, run in this process. Neither is a plain error
    /// that says how to get one.
    public static func read() throws(Census.Server.Error) -> Self {
        if let token = Environment.read("GH_TOKEN"), !token.isEmpty { return .init(token) }
        let missing = Census.Server.Error.configuration(
            "no GitHub token: set GH_TOKEN, or install the GitHub command line and sign in with `gh auth login`"
        )
        let output: Process.Output
        do throws(Process.Error) {
            output = try Process.Spawn.run(
                .init(executable: "gh", arguments: ["auth", "token"], stdout: .pipe, stderr: .pipe, timeout: .seconds(30))
            )
        } catch {
            throw missing
        }
        guard output.status == .exited(code: 0), let bytes = output.stdout else { throw missing }
        let token = Swift.String(decoding: bytes, as: Swift.UTF8.self).filter { !$0.isWhitespace }
        guard !token.isEmpty else { throw missing }
        return .init(token)
    }
}

extension Census.Server.Token {
    /// GitHub's API over `http`, asked with this token.
    public func api(over http: HTTP.Client) throws(Census.Server.Error) -> GitHub.API {
        do throws(IETF.RFC.`9110`.Field.Error) {
            return GitHub.API(over: try GitHub.client(token: value, agent: "census", version: "2022-11-28", over: http))
        } catch {
            throw .configuration("the GitHub token cannot be sent in a header")
        }
    }
}
