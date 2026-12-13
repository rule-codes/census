import Byte
import Cardinal
public import Census
import Census_Inventory
public import GitHub
public import HTTP
public import HTTP_Client
import IETF_RFC_3986
import IETF_RFC_9110
public import JSON
import Tagged
public import Time

extension Census.Server {
    public enum Placement {}
}

extension Census.Server.Placement {
    /// Every repository of `owners`, archived ones included, each with its visibility, listed at `at` over `http` with
    /// `token`; with `public`, the public ones alone, and the listing is not complete. An account's private
    /// repositories are listed only when `token` is that account's. A listing is whole or fails: an owner that answers
    /// fewer repositories than it counts fails it. An owner GitHub does not know is listed as gone, so that its
    /// repositories leave the inventory. It states nothing of any repository: what census's inventory states stays.
    public static func listing(
        owners: [GitHub.Owner.Login],
        public: Swift.Bool = false,
        at: Time.Instant,
        http: HTTP.Client,
        token: Census.Server.Token,
        progress: @escaping @Sendable (Swift.String) -> Void = { _ in }
    ) async throws(Census.Server.Error) -> Census.Placement.Listing {
        guard !owners.isEmpty else { throw .configuration("no owner is named to list") }
        let github = try token.api(over: http)
        var placements: [Census.Placement] = []
        var listed: [GitHub.Owner.Login] = []
        var gone: [GitHub.Owner.Login] = []
        for owner in owners {
            let read = try await Self.entries(of: owner, public: `public`, github: github)
            guard read.kind != nil else {
                progress("GitHub knows no owner \(owner): its repositories leave the inventory")
                gone.append(owner)
                continue
            }
            let repositories = read.entries.map { Self.placement($0, of: owner) }
            progress("placed \(repositories.count) repositories of \(owner), \(repositories.count { $0.visibility != .public }) of them not public")
            placements += repositories
            listed.append(owner)
        }
        return Census.Placement.Listing(owners: listed, placements: placements, at: at, complete: !`public`, gone: gone)
    }

    /// Every repository of `owner`, page by page, with what kind of owner it is; no kind when GitHub knows no such
    /// owner. It fails when the pages hold fewer repositories than GitHub counts.
    static func entries(
        of owner: GitHub.Owner.Login,
        public: Swift.Bool,
        github: GitHub.API
    ) async throws(Census.Server.Error) -> (kind: GitHub.Owner.Kind?, entries: [GitHub.Owner.Repositories.Entry]) {
        var request: GitHub.Owner.Repositories? = .init(owner: owner, public: `public`)
        var kind: GitHub.Owner.Kind?
        var entries: [GitHub.Owner.Repositories.Entry] = []
        var total: Cardinal = 0
        var pages = 0
        while let asked = request {
            guard pages < 1_000 else { throw .configuration("GitHub lists more than 1000 pages of repositories of \(owner)") }
            let page: GitHub.Owner.Repositories.Page
            do throws(GitHub.Failure) {
                page = try await github.owners.repositories(asked)
            } catch {
                throw .configuration("GitHub's GraphQL API answered: \(error)")
            }
            guard let found = page.kind else { return (nil, []) }
            kind = found
            total = page.total
            entries += page.entries
            pages += 1
            request = asked.next(after: page)
        }
        guard Cardinal(UInt(entries.count)) == total else {
            throw .configuration("GitHub listed \(entries.count) of the \(total) repositories of \(owner): the listing is not whole")
        }
        return (kind, entries)
    }

    public static func placement(_ entry: GitHub.Owner.Repositories.Entry, of owner: GitHub.Owner.Login) -> Census.Placement {
        Census.Placement(
            repository: .init(owner: owner, name: entry.name),
            visibility: entry.visibility,
            archived: entry.archived,
            description: entry.description
        )
    }

    public static func owners(from address: Swift.String, http: HTTP.Client) async throws(Census.Server.Error) -> [GitHub.Owner.Login] {
        let owners = (try await Self.document(from: address, http: http)["owners"].array ?? []).map { Swift.String($0) }.filter { !$0.isEmpty }
        guard !owners.isEmpty else { throw .configuration("\(address) names no owner") }
        return owners.map { GitHub.Owner.Login($0) }
    }

    public static func held(from address: Swift.String, http: HTTP.Client) async throws(Census.Server.Error) -> [Census.Placement] {
        try Self.held(try await Self.document(from: address, http: http), from: address)
    }

    public static func held(_ document: JSON, from address: Swift.String) throws(Census.Server.Error) -> [Census.Placement] {
        var placements: [Census.Placement] = []
        for row in document["placement"].array ?? [] {
            guard
                let repository = GitHub.Repository.Slug(Swift.String(row["repository"])),
                let visibility = GitHub.Repository.Visibility(rawValue: Swift.String(row["visibility"])),
                let archived = Bool(row["archived"])
            else { throw .configuration("\(address) holds a repository that census cannot read") }
            let description = row["description"].isString && !Swift.String(row["description"]).isEmpty ? Swift.String(row["description"]) : nil
            do throws(Census.Inventory.Error) {
                placements.append(
                    .init(repository: repository, visibility: visibility, archived: archived, description: description, statement: try .init(row, of: repository))
                )
            } catch {
                throw .configuration("\(address): \(error)")
            }
        }
        return placements
    }

    static func document(from address: Swift.String, http: HTTP.Client) async throws(Census.Server.Error) -> JSON {
        let resource: IETF.RFC.`3986`.URI
        do throws(IETF.RFC.`3986`.Error) {
            resource = try IETF.RFC.`3986`.URI(address)
        } catch {
            throw .configuration("\(address) is no address: \(error)")
        }
        var headers = IETF.RFC.`9110`.Message.Headers()
        do throws(IETF.RFC.`9110`.Field.Error) {
            headers.append(try .init(name: "User-Agent", value: "census"))
        } catch {
            throw .configuration("a header of the request to \(address) could not be written")
        }
        let message = IETF.RFC.`9110`.Message.Request<[Byte]>(method: .get, target: .resource(resource), headers: headers, content: nil)
        let response: IETF.RFC.`9110`.Message.Response<[Byte]>
        do throws(HTTP.Client.Error) {
            response = try await http.send(message)
        } catch {
            throw .configuration("\(address) could not be reached: \(error)")
        }
        guard response.status.isSuccessful else { throw .configuration("\(address) answered \(response.status.code)") }
        do throws(JSON.Error) {
            return try JSON.parse(Swift.String(decoding: (response.content ?? []).map(\.underlying), as: Swift.UTF8.self))
        } catch {
            throw .configuration("\(address) answered what is no JSON")
        }
    }
}
