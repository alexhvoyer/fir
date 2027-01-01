import Foundation
import Testing
import WebKit
@testable import Fir

/// Filter lists come from the network and are written for other blockers: what WebKit reads differently must
/// neither block pages, nor switch blocking off, nor drop the filters beside it.
@MainActor @Suite struct FilterListConverterTests {
    @Test func blocksWhatPagesLoadButNoPageItself() throws {
        let rule = try #require(rules("||click.example.com^").first)
        let types = try #require(trigger(rule)["resource-type"] as? [String])
        #expect(action(rule) == "block")
        #expect(types.contains("script") && types.contains("image") && types.contains("child-document"))
        #expect(!types.contains("document") && !types.contains("top-document"))
    }

    /// Lists of malicious sites mean the page too.
    @Test func allCoversThePageItself() throws {
        let rule = try #require(rules("||evil.example^$all").first)
        let types = try #require(trigger(rule)["resource-type"] as? [String])
        #expect(types.contains("top-document") && types.contains("script"))
    }

    @Test(arguments: [("||a.example^$script", ["script"]), ("||a.example^$subdocument", ["child-document"]),
                      ("||a.example^$script,subdocument", ["child-document", "script"])])
    func keepsNamedTypes(_ filter: String, _ types: [String]) throws {
        let rule = try #require(rules(filter).first)
        #expect(trigger(rule)["resource-type"] as? [String] == types)
    }

    @Test(arguments: ["document", "elemhide"])
    func pageExceptionCoversOnlyItsAddress(_ option: String) throws {
        let rule = try #require(rules("@@||mail.example/dynamic/auth/$\(option)").first)
        #expect(action(rule) == "ignore-previous-rules")
        #expect(trigger(rule)["if-domain"] == nil)
        let filter = try #require((trigger(rule)["if-top-url"] as? [String])?.first)
        #expect("https://mail.example/dynamic/auth/1".range(of: filter, options: .regularExpression) != nil)
        #expect("https://mail.example/inbox".range(of: filter, options: .regularExpression) == nil)
    }

    @Test func siteExceptionCoversTheSite() throws {
        let rule = try #require(rules("@@||shop.example^$document").first)
        let filter = try #require((trigger(rule)["if-top-url"] as? [String])?.first)
        #expect("https://www.shop.example/a".range(of: filter, options: .regularExpression) != nil)
        #expect("https://notshop.example/a".range(of: filter, options: .regularExpression) == nil)
    }

    /// WebKit can't hold both the address and the domains, and either one alone would allow too much.
    @Test func skipsPageExceptionsWithDomains() {
        #expect(rules("@@||a.example/x$document,domain=b.example").isEmpty)
    }

    @Test func pageExceptionKeepsItsRequestPart() {
        let rules = rules("@@||a.example/x$document,subdocument")
        #expect(rules.count == 2)
        #expect(rules.contains { trigger($0)["resource-type"] as? [String] == ["child-document"] })
    }

    /// `ignore-previous-rules` undoes all before it: placed after the blocking, this one would stop that too.
    @Test func hidingExceptionLeavesBlockingOn() {
        let actions = rules("||ads.example^\n##.ad\n@@||a.example^$elemhide\n@@||ok.example^").map(action)
        #expect(actions == ["css-display-none", "ignore-previous-rules", "block", "ignore-previous-rules"])
    }

    @Test(arguments: [".banner { height: 0 !important; }", ".x {display:none!important;}", "+js(noop)", "div:has-text(ad)", "^script"])
    func skipsWhatIsNotASelector(_ selector: String) {
        let hiding = FilterListConverter.convert(["a.example##\(selector)\na.example##.ad"]).hiding
        #expect(hiding.count == 1)
        #expect((hiding.first?["action"] as? [String: Any])?["selector"] as? String == ".ad")
    }

    /// WebKit refuses the whole list over one name or pattern it doesn't know.
    @Test func webKitTakesEveryKindOfRule() async throws {
        let list = """
            ||a.example^
            ||a.example^$all
            ||a.example^$third-party,script,subdocument,popup,ping,other,xmlhttprequest,websocket,media,font,stylesheet,image
            /banner/*/ad.$domain=b.example|~c.b.example
            ##.ad
            b.example##.ad
            @@||b.example/x?a=$document
            @@://b.example/ads$elemhide
            @@||b.example^$script
            """
        let rules = FilterListConverter.convert([list]).rules(includeHiding: true)
        #expect(rules.count == 9)
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try #require(WKContentRuleListStore(url: folder))
        let json = try #require(FilterListConverter.json(rules))
        let compiled = try await store.compileContentRuleList(forIdentifier: "test", encodedContentRuleList: json)
        #expect(compiled != nil)
    }

    private func rules(_ list: String) -> [[String: Any]] { FilterListConverter.convert([list]).rules(includeHiding: true) }
    private func trigger(_ rule: [String: Any]) -> [String: Any] { rule["trigger"] as? [String: Any] ?? [:] }
    private func action(_ rule: [String: Any]) -> String { (rule["action"] as? [String: Any])?["type"] as? String ?? "" }
}
