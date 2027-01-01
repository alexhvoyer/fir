import Foundation
import Testing
@testable import Fir

/// A search must reach the engine as typed.
@Suite struct SearchEngineTests {
    @Test(arguments: SearchEngine.presets) func aPlusReachesTheEngine(_ engine: SearchEngine) throws {
        let url = try #require(engine.url(for: "c++ & 1+1"))
        #expect(url.query()?.contains("+") == false)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        #expect(items?.map(\.value) == ["c++ & 1+1"])
        #expect(engine.suggestionsURL(for: "c++")?.query()?.contains("+") != true)
    }

    @Test func aPlusReachesTheSuggestionsOfKeywordEngines() throws {
        for id in ["wikipedia", "youtube"] {
            let site = try #require(SearchSites.builtIn.first { $0.id == id })
            let query = try #require(site.suggestionsURL(for: "c++")?.query())
            #expect(query.contains("c%2B%2B"))
        }
    }
}
