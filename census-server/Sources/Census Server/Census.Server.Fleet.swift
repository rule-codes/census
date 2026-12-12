public import Census
public import Census_Reader
public import GitHub
import HTTP_Client
import HTTP_Client_Network
import Operation
import Operation_Walk
public import Tagged

extension Census.Server {
    /// The fleet as GitHub holds it now: every repository of a control organization and of the accounts named. Archived and disabled repositories are left out, and so are an
    /// account's empty repositories, which have no commit to read. A fork stays: an Institute package may be one, as
    /// a fork of the package it carries on.
    public enum Fleet {}
}

extension Census.Server.Fleet {
    /// The roster of the fleet: every repository of the control organization `control`, with every repository of
    /// `accounts`. Each owner is listed over GitHub's API with `token`.
    public static func roster(
        control: GitHub.Owner.Login,
        accounts: [GitHub.Owner.Login],
        token: Census.Server.Token,
        progress: @escaping @Sendable (Swift.String) -> Void = { _ in }
    ) async throws(Census.Server.Error) -> Census.Reader.Roster {
        let github = try token.api(over: .network(limit: 33_554_432, timeout: .seconds(60)))
        var repositories = try await listing(control, github: github)
        progress("listed \(repositories.count) repositories of \(control)")
        for account in accounts {
            let listed = try await Self.account(account, github: github)
            progress("listed \(listed.count) repositories of \(account)")
            repositories += listed
        }
        return .init(repositories)
    }

    /// Every repository of `organization` that is neither archived nor disabled.
    static func listing(_ organization: GitHub.Owner.Login, github: GitHub.API) async throws(Census.Server.Error) -> [GitHub.Repository.Slug] {
        guard let size = GitHub.Page.Size(rawValue: 100), let limit = Operation.Walk.Limit(pages: 100, items: 10_000)
        else { throw .configuration("the listing's limits are out of range") }
        let request = GitHub.Organization.Repositories(organization: .init(organization.underlying), type: .all, page: .first, size: size)
        do {
            let summaries = try await GitHub.Traversal.walk(
                github.organizations,
                GitHub.Organizations.Repositories.self,
                from: request,
                limit: limit,
                duplicate: .first,
                order: .server
            )
            return summaries.filter { !$0.archived && !$0.disabled }.map { .init(owner: organization, name: $0.name) }
        } catch {
            throw .configuration("cannot list the repositories of \(organization): \(error)")
        }
    }

    /// Every repository of the account `login` that is neither archived nor empty, private ones included when the
    /// token is that account's.
    static func account(_ login: GitHub.Owner.Login, github: GitHub.API) async throws(Census.Server.Error) -> [GitHub.Repository.Slug] {
        let listed = try await Census.Server.Placement.entries(of: login, public: false, github: github)
        guard listed.kind != nil else { throw .configuration("cannot list the repositories of \(login): GitHub knows no such owner") }
        return listed.entries.filter { !$0.archived && !$0.empty }.map { .init(owner: login, name: $0.name) }
    }
}
