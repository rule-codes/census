public import Census
public import Census_Reader
public import GitHub
import GitHub_HTTP_Client
import HTTP_Client
import HTTP_Client_Network
import JSON
import Process
public import Tagged

extension Census.Server {
    /// The fleet as GitHub holds it now: every repository of a control organization and of the accounts named. Archived and disabled repositories are left out, and so are an
    /// account's empty repositories, which have no commit to read. A fork stays: an Institute package may be one, as
    /// a fork of the package it carries on.
    public enum Fleet {}
}

extension Census.Server.Fleet {
    /// The roster of the fleet: every repository of the control organization `control`, with every repository of
    /// `accounts`. Each organization is listed over GitHub's API with `token`.
    public static func roster(
        control: GitHub.Owner.Login,
        accounts: [GitHub.Owner.Login],
        token: Census.Server.Token,
        progress: @escaping @Sendable (Swift.String) -> Void = { _ in }
    ) async throws(Census.Server.Error) -> Census.Reader.Roster {
        let client = GitHub.Organization.Repositories.Client(
            http: .network(limit: 33_554_432, timeout: .seconds(60)),
            token: token.value
        )
        var repositories = try await listing(control, client: client)
        progress("listed \(repositories.count) repositories of \(control)")
        for account in accounts {
            let listed = try Self.account(account)
            progress("listed \(listed.count) repositories of \(account)")
            repositories += listed
        }
        return .init(repositories)
    }

    /// Every repository of `organization` that is neither archived nor disabled.
    static func listing(
        _ organization: GitHub.Owner.Login,
        client: GitHub.Organization.Repositories.Client
    ) async throws(Census.Server.Error) -> [GitHub.Repository.Slug] {
        guard let first = GitHub.Page.Number(rawValue: 1), let size = GitHub.Page.Size(rawValue: 100),
            let limit = GitHub.Traversal.Limit(pages: 100, items: 10_000)
        else { throw .configuration("the listing's limits are out of range") }
        let request = GitHub.Organization.Repositories(
            organization: .init(organization.underlying),
            type: .all,
            page: first,
            size: size
        )
        do {
            let summaries = try await client.all(request, limit: limit, duplicate: .first, order: .server)
            return summaries.filter { !$0.archived && !$0.disabled }.map { .init(owner: organization, name: $0.name) }
        } catch {
            throw .configuration("cannot list the repositories of \(organization): \(error)")
        }
    }

    /// Every repository of the account `login` that is neither archived nor empty, as the GitHub command line
    /// lists it for the account it is signed in as, private ones included. A stand-in until github answers
    /// `GitHub.User.Repositories.Client` over HTTP (rule-codes/github#2); it is deleted then.
    static func account(_ login: GitHub.Owner.Login) throws(Census.Server.Error) -> [GitHub.Repository.Slug] {
        let output: Process.Output
        do throws(Process.Error) {
            output = try Process.Spawn.run(
                .init(
                    executable: "gh",
                    arguments: ["repo", "list", login.underlying, "--no-archived", "--limit", "10000", "--json", "nameWithOwner,isEmpty"],
                    stdout: .pipe,
                    stderr: .pipe,
                    timeout: .seconds(120)
                )
            )
        } catch {
            throw .configuration("cannot list the repositories of \(login): the GitHub command line did not run (\(error))")
        }
        guard output.status == .exited(code: 0), let bytes = output.stdout else {
            throw .configuration("cannot list the repositories of \(login): sign in with `gh auth login`")
        }
        let listing: JSON
        do throws(JSON.Error) {
            listing = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
        } catch {
            throw .configuration("cannot read the repositories of \(login): \(error)")
        }
        return (listing.array ?? []).compactMap { entry -> GitHub.Repository.Slug? in
            guard Bool(entry["isEmpty"]) == false, let name = Swift.String(Optional(entry["nameWithOwner"])) else { return nil }
            return GitHub.Repository.Slug(name)
        }
    }
}
