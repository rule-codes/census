public import Census
public import HTML
import Census_API

extension Census.HTML {
    /// A whole page: its title, the links between the census's pages, the link to its JSON copy, and its content.
    public struct Document<Content: HTML.View & Sendable>: Sendable {
        let title: Swift.String
        let copy: Swift.String
        let content: Content

        public init(title: Swift.String, copy: Swift.String, content: Content) {
            self.title = title
            self.copy = copy
            self.content = content
        }
    }
}

extension Census.HTML.Document: HTML.View {
    public var body: some HTML.View {
        HTML.Doctype()
        html {
            head {
                meta(charset: "utf-8")
                meta(name: .viewport, content: "width=device-width, initial-scale=1")
                HTML.Title.Element { "\(title) · census · rule.codes" }
                HTML.Tag.Element(for: HTML.Style.Element.self) { Self.sheet }
            }
            HTML.Tag.Element(for: HTML.Body.Element.self) {
                nav {
                    a(href: .init(value: Census.Pages.address(worklist: nil))) { "Work list" }
                    " · "
                    a(href: .init(value: Census.Pages.address(findings: nil))) { "Findings" }
                    " · "
                    a(href: .init(value: Census.Pages.address(runs: .page))) { "Runs" }
                    " · "
                    a(href: .init(value: copy)) { "JSON" }
                }
                h1 { title }
                content
            }
        }
        .attribute("lang", "en")
    }

    /// The page's few rules of style, kept in the page so that it needs no second request.
    static var sheet: Swift.String {
        "body{font:15px/1.5 system-ui,sans-serif;margin:2rem auto;max-width:72rem;padding:0 1rem;color:#1d1d1f;background:#fff}"
            + "@media(prefers-color-scheme:dark){body{color:#f5f5f7;background:#111}a{color:#6cb4ff}}"
            + "table{border-collapse:collapse;width:100%}th,td{text-align:left;vertical-align:top;padding:.3rem .6rem;border-bottom:1px solid #8884}"
            + "nav{margin-bottom:1rem}code{font:13px ui-monospace,monospace}"
    }
}
