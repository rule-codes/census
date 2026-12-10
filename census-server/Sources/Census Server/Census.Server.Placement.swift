import Byte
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
    static let endpoint = "https://api.github.com/graphql"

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
        var placements: [Census.Placement] = []
        var listed: [GitHub.Owner.Login] = []
        var gone: [GitHub.Owner.Login] = []
        for owner in owners {
            let kind = try await Self.answer(
                "query($owner: String!) { repositoryOwner(login: $owner) { __typename } }",
                variables: [("owner", .string(owner.underlying))],
                http: http,
                token: token
            )
            guard !kind["repositoryOwner"].isNull else {
                progress("GitHub knows no owner \(owner): its repositories leave the inventory")
                gone.append(owner)
                continue
            }
            let field: Swift.String
            switch Swift.String(kind["repositoryOwner"]["__typename"]) {
            case "Organization": field = "organization"
            case "User": field = "user"
            default: throw .configuration("GitHub answered an owner \(owner) that census cannot read")
            }
            let repositories = try await Self.repositories(of: owner, as: field, public: `public`, http: http, token: token)
            progress("placed \(repositories.count) repositories of \(owner), \(repositories.count { $0.visibility != .public }) of them not public")
            placements += repositories
            listed.append(owner)
        }
        return Census.Placement.Listing(owners: listed, placements: placements, at: at, complete: !`public`, gone: gone)
    }

    static func repositories(
        of owner: GitHub.Owner.Login,
        as field: Swift.String,
        public: Swift.Bool,
        http: HTTP.Client,
        token: Census.Server.Token
    ) async throws(Census.Server.Error) -> [Census.Placement] {
        let affiliation = (field == "user" ? ", ownerAffiliations: OWNER" : "") + (`public` ? ", privacy: PUBLIC" : "")
        let query = """
            query($owner: String!, $after: String) { \(field)(login: $owner) { repositories(first: 100, after: $after\(affiliation)) { \
            totalCount pageInfo { hasNextPage endCursor } nodes { name visibility isArchived description } } } }
            """
        var placements: [Census.Placement] = []
        var after: JSON = .null
        var total = 0
        while true {
            let answer = try await Self.answer(query, variables: [("owner", .string(owner.underlying)), ("after", after)], http: http, token: token)
            let page = answer[field]["repositories"]
            guard page.isObject, let count = Swift.Int(page["totalCount"]) else { throw .configuration("GitHub lists no repositories of \(owner)") }
            total = count
            for node in page["nodes"].array ?? [] {
                guard let placement = Self.placement(node, of: owner) else {
                    throw .configuration("GitHub answered a repository of \(owner) that census cannot read")
                }
                placements.append(placement)
            }
            guard Bool(page["pageInfo"]["hasNextPage"]) == true else { break }
            after = page["pageInfo"]["endCursor"]
        }
        guard placements.count == total else {
            throw .configuration("GitHub listed \(placements.count) of the \(total) repositories of \(owner): the listing is not whole")
        }
        return placements
    }

    public static func placement(_ node: JSON, of owner: GitHub.Owner.Login) -> Census.Placement? {
        let name = Swift.String(node["name"])
        guard
            !name.isEmpty,
            let visibility = GitHub.Repository.Visibility(rawValue: Swift.String(node["visibility"]).lowercased()),
            let archived = Bool(node["isArchived"])
        else { return nil }
        let description =
            node["description"].isString && !Swift.String(node["description"]).isEmpty
            ? Swift.String(node["description"]) : nil
        return Census.Placement(
            repository: .init(owner: owner, name: .init(name)),
            visibility: visibility,
            archived: archived,
            description: description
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

    static func answer(
        _ query: Swift.String,
        variables: [(Swift.String, JSON)],
        http: HTTP.Client,
        token: Census.Server.Token
    ) async throws(Census.Server.Error) -> JSON {
        let body = [Byte](utf8: JSON.object([("query", .string(query)), ("variables", .object(variables))]).serialize())
        let resource: IETF.RFC.`3986`.URI
        do throws(IETF.RFC.`3986`.Error) {
            resource = try IETF.RFC.`3986`.URI(endpoint)
        } catch {
            throw .configuration("\(endpoint) is no address: \(error)")
        }
        var headers = IETF.RFC.`9110`.Message.Headers()
        do throws(IETF.RFC.`9110`.Field.Error) {
            headers.append(try .init(name: "Content-Type", value: "application/json"))
            headers.append(try .init(name: "Authorization", value: "Bearer \(token.value)"))
            headers.append(try .init(name: "User-Agent", value: "census"))
        } catch {
            throw .configuration("a header of the request to GitHub could not be written")
        }
        let message = IETF.RFC.`9110`.Message.Request<[Byte]>(method: .post, target: .resource(resource), headers: headers, content: body)
        let response: IETF.RFC.`9110`.Message.Response<[Byte]>
        do throws(HTTP.Client.Error) {
            response = try await http.send(message)
        } catch {
            throw .configuration("GitHub's GraphQL API could not be reached: \(error)")
        }
        let text = Swift.String(decoding: (response.content ?? []).map(\.underlying), as: Swift.UTF8.self)
        guard response.status.isSuccessful else { throw .configuration("GitHub's GraphQL API answered \(response.status.code)") }
        let json: JSON
        do throws(JSON.Error) {
            json = try JSON.parse(text)
        } catch {
            throw .configuration("GitHub's GraphQL API answered what is no JSON")
        }
        if let errors = json["errors"].array, !errors.isEmpty {
            throw .configuration("GitHub's GraphQL API answered: \(errors.map { Swift.String($0["message"]) }.joined(separator: "; "))")
        }
        guard json["data"].isObject else { throw .configuration("GitHub's GraphQL API answered no data") }
        return json["data"]
    }
}
