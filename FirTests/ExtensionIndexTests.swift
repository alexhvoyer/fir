import Testing
@testable import Fir

/// The saved list of add-ons is the only way back to an add-on's data.
@MainActor @Suite struct ExtensionIndexTests {
    /// Dropped from the list, an add-on that hadn't loaded yet lost its scripts and settings for good.
    @Test func keepsAddOnsThatAreNotLoaded() {
        let index: [[String: Any]] = [["id": "a", "enabled": true], ["id": "b", "pageMenu": true], ["id": "c"]]
        let saved = ExtensionManager.merged([["id": "c", "enabled": false], ["id": "d"]], into: index)
        #expect(saved.map { $0["id"] as? String } == ["a", "b", "c", "d"])
        #expect(saved[1]["pageMenu"] as? Bool == true)
        #expect(saved[2]["enabled"] as? Bool == false)
    }
}
