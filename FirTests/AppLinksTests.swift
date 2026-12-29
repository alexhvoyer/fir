import Foundation
import Testing
@testable import Fir

/// A page picks the link, so which one opens an app without a question is a security rule.
@Suite struct AppLinksTests {
    private func decide(_ scheme: String, _ saved: AppLinks.Answer? = nil, isPrivate: Bool = false, tapped: Bool = true,
                        mayOpenUnasked: Bool = true) -> AppLinks.Decision {
        AppLinks.decide(scheme, saved: saved, isPrivate: isPrivate, tapped: tapped, mayOpenUnasked: mayOpenUnasked)
    }

    @Test(arguments: ["reddit", "mailto", "sms"]) func asksUntilAnswered(_ scheme: String) {
        #expect(decide(scheme) == .ask([.once, .always, .never]))
    }

    @Test(arguments: [true, false]) func savedAnswerCountsWithAndWithoutATap(_ tapped: Bool) {
        #expect(decide("reddit", .always, tapped: tapped) == .open)
        #expect(decide("reddit", .never, tapped: tapped) == .refuse)
    }

    @Test func secondOpenWithoutTheUserAsks() {
        #expect(decide("reddit", .always, mayOpenUnasked: false) == .ask([.once, .always, .never]))
        #expect(decide("reddit", .never, mayOpenUnasked: false) == .refuse)
    }

    @Test(arguments: ["itms", "itmss", "itms-apps", "itms-appss", "itms-services", "itms-beta",
                      "marketplace-kit", "shortcuts", "workflow", "app-prefs", "app-settings", "prefs"])
    func neverOpensUnasked(_ scheme: String) {
        #expect(decide(scheme) == .ask([.once, .never]))
        #expect(decide(scheme, .always) == .ask([.once, .never]))
        #expect(decide(scheme, .never) == .refuse)
    }

    @Test func privateTabsIgnoreAnswersAndOfferNoneToKeep() {
        #expect(decide("reddit", .always, isPrivate: true) == .ask([.once]))
        #expect(decide("reddit", .never, isPrivate: true) == .ask([.once]))
    }

    @Test(arguments: ["tel", "facetime", "facetime-audio"]) func callsAreNeverRemembered(_ scheme: String) {
        #expect(decide(scheme, tapped: true) == .open)
        #expect(decide(scheme, .always, tapped: false) == .ask([.once]))
        #expect(decide(scheme, .never, tapped: true) == .open)
    }

    private func decideWeb(_ saved: AppLinks.Answer? = nil, site: String = "reddit.com", hasApp: Bool = false,
                           isPrivate: Bool = false, mayOpenUnasked: Bool = true) -> AppLinks.Decision {
        AppLinks.decideWeb(site, saved: saved, hasApp: hasApp, isPrivate: isPrivate, mayOpenUnasked: mayOpenUnasked)
    }

    @Test func webLinkOpensOnceThenAsks() {
        #expect(decideWeb() == .open)
        #expect(decideWeb(hasApp: true) == .ask([.once, .always, .never]))
    }

    @Test(arguments: [true, false]) func webLinkFollowsTheSavedAnswer(_ hasApp: Bool) {
        #expect(decideWeb(.always, hasApp: hasApp) == .open)
        #expect(decideWeb(.never, hasApp: hasApp) == .refuse)
    }

    @Test func secondWebOpenFromOneTapStaysInFirOrAsks() {
        #expect(decideWeb(mayOpenUnasked: false) == .refuse)
        #expect(decideWeb(hasApp: true, mayOpenUnasked: false) == .ask([.once, .always, .never]))
        #expect(decideWeb(.always, mayOpenUnasked: false) == .ask([.once, .always, .never]))
    }

    @Test(arguments: ["apps.apple.com", "itunes.apple.com", "testflight.apple.com", "icloud.com"])
    func appStoreSitesNeverGetAlways(_ site: String) {
        #expect(decideWeb(site: site, hasApp: true) == .ask([.once, .never]))
        #expect(decideWeb(.always, site: site, hasApp: true) == .ask([.once, .never]))
        #expect(decideWeb(.never, site: site) == .refuse)
    }

    @Test(arguments: [nil, AppLinks.Answer.always, .never]) func privateWebLinkNeverOpensUnasked(_ saved: AppLinks.Answer?) {
        #expect(decideWeb(saved, hasApp: true, isPrivate: true) == .ask([.once]))
        #expect(decideWeb(saved, isPrivate: true) == (saved == nil ? .refuse : .ask([.once])))
    }

    @Test(arguments: [
        ("https://www.reddit.com/r/ios", "reddit.com"), ("https://m.youtube.com/watch", "youtube.com"),
        ("http://Maps.Apple.com/?q=a", "maps.apple.com"), ("https://m.co/a", "m.co"),
        ("https://localhost:80/", "localhost"),
    ]) func answersArePerSite(_ address: String, _ site: String) throws {
        #expect(AppLinks.site(try #require(URL(string: address))) == site)
    }

    @Test(arguments: ["reddit://a.com/b", "about:blank", "mailto:a@b.c"]) func otherSchemesHaveNoSite(_ address: String) throws {
        #expect(AppLinks.site(try #require(URL(string: address))) == nil)
    }

    @Test func longSiteKeepsItsEnd() {
        #expect(AppLinks.siteLabel(String(repeating: "bank.com.", count: 9) + "evil.example").hasSuffix("evil.example"))
    }

    @MainActor @Test func notedSitesGoWithHistory() {
        let defaults = UserDefaults.standard, links = AppLinks.shared
        let remember = defaults.object(forKey: SettingsKey.rememberHistory)
        defer {
            links.forgetAppSites()
            defaults.set(remember, forKey: SettingsKey.rememberHistory)
        }
        defaults.set(true, forKey: SettingsKey.rememberHistory)
        links.note("a.example", hasApp: true)
        #expect(defaults.stringArray(forKey: AppLinks.appSitesKey)?.contains("a.example") == true)
        links.forgetAppSites()
        #expect(!links.hasApp("a.example"))
        #expect(defaults.object(forKey: AppLinks.appSitesKey) == nil)

        defaults.set(false, forKey: SettingsKey.rememberHistory)
        links.note("b.example", hasApp: true)
        #expect(links.hasApp("b.example"))
        #expect(defaults.object(forKey: AppLinks.appSitesKey) == nil)
    }
}
