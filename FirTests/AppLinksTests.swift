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
}
