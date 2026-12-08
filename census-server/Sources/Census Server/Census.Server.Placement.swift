import Byte
public import Census
import Census_Reader
public import GitHub
public import HTTP
public import HTTP_Client
import IETF_RFC_3986
import IETF_RFC_9110
public import JSON
import Tagged
public import Time

extension Census.Server {
    /// Where every repository of the owners the control organization names is held, as GitHub's GraphQL API lists
    /// them: one request answers a hundred repositories with the text of each one's `.github/metadata.yaml`, so no
    /// repository is cloned or read. A stand-in until rule-codes/github#5 lists an owner's repositories with a file of
    /// each; it is deleted then.
    public enum Placement {}
}

extension Census.Server.Placement {
    /// Where GitHub's GraphQL API answers.
    static let endpoint = "https://api.github.com/graphql"

    /// Every repository of the organizations and accounts that `control`'s `.github` repository states under `places:`,
    /// archived ones included, each with its visibility and the class its own metadata states, listed at `at` over
    /// `http` with `token`. An account's private repositories are listed only when `token` is that account's. A
    /// listing is whole or fails: an owner that answers fewer repositories than it counts fails it, and so does
    /// control metadata that names no owner.
    public static func listing(
        control: GitHub.Owner.Login,
        at: Time.Instant,
        http: HTTP.Client,
        token: Census.Server.Token,
        progress: @escaping @Sendable (Swift.String) -> Void = { _ in }
    ) async throws(Census.Server.Error) -> Census.Placement.Listing {
        let stated = try await Self.answer(
            """
            query($owner: String!) { repository(owner: $owner, name: ".github") { object(expression: "HEAD:.github/metadata.yaml") { ... on Blob { text } } } }
            """,
            variables: [("owner", .string(control.underlying))],
            http: http,
            token: token
        )
        let file = stated["repository"]["object"]["text"]
        guard file.isString else { throw .configuration("\(control)/.github states no .github/metadata.yaml") }
        let text = Swift.String(file)
        let owners: Census.Placement.Owners
        do throws(Census.Reader.Error) {
            owners = try Census.Placement.Owners(yaml: text)
        } catch {
            throw .configuration("\(control)/.github: \(error)")
        }
        guard !(owners.organizations + owners.accounts).isEmpty else { throw .configuration("\(control)/.github names no owner under places:") }
        var placements: [Census.Placement] = []
        for (owner, field) in owners.organizations.map({ ($0, "organization") }) + owners.accounts.map({ ($0, "user") }) {
            let listed = try await Self.repositories(of: owner, as: field, http: http, token: token)
            progress("placed \(listed.count) repositories of \(owner), \(listed.count { $0.visibility != .public }) of them not public")
            placements += listed
        }
        return Census.Placement.Listing(owners: owners.organizations + owners.accounts, placements: placements, at: at)
    }

    /// Every repository `owner` holds, page by page; `field` is `organization` or `user`, which GitHub asks apart.
    static func repositories(
        of owner: GitHub.Owner.Login,
        as field: Swift.String,
        http: HTTP.Client,
        token: Census.Server.Token
    ) async throws(Census.Server.Error) -> [Census.Placement] {
        let affiliation = field == "user" ? ", ownerAffiliations: OWNER" : ""
        let query = """
            query($owner: String!, $after: String) { \(field)(login: $owner) { repositories(first: 100, after: $after\(affiliation)) { \
            totalCount pageInfo { hasNextPage endCursor } \
            nodes { name visibility isArchived object(expression: "HEAD:.github/metadata.yaml") { ... on Blob { text } } } } } }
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

    /// The placement of the repository of `owner` that `node` of a GraphQL listing describes: its `name`,
    /// `visibility`, `isArchived`, and the class the text of its `.github/metadata.yaml` states, none when it has no
    /// such file or the file cannot be read; nil when the node lacks a name, a visibility or whether it is archived.
    public static func placement(_ node: JSON, of owner: GitHub.Owner.Login) -> Census.Placement? {
        let name = Swift.String(node["name"])
        guard
            !name.isEmpty,
            let visibility = GitHub.Repository.Visibility(rawValue: Swift.String(node["visibility"]).lowercased()),
            let archived = Bool(node["isArchived"])
        else { return nil }
        let file = node["object"]["text"]
        return Census.Placement(
            repository: .init(owner: owner, name: .init(name)),
            visibility: visibility,
            archived: archived,
            class: file.isString ? Census.Revision.Metadata(yaml: Swift.String(file)).class : nil
        )
    }

    /// The `data` GitHub's GraphQL API answers `query` with `variables`; an answer with errors, or none, fails.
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
