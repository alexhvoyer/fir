import Testing
@testable import Fir

/// A page that never answers must not hold the search, nor outlive a closed sheet.
@MainActor @Suite struct IntelligenceSearchTests {
    /// Ignores cancellation, as a script call to a stuck page does.
    private func never() async -> Int? {
        await withCheckedContinuation { (continuation: CheckedContinuation<Int?, Never>) in
            Task.detached {
                try? await Task.sleep(for: .seconds(20))
                continuation.resume(returning: 1)
            }
        }
    }

    @Test func aStuckPageIsGivenUpAtTheLimit() async {
        let start = ContinuousClock.now
        #expect(await IntelligenceSearch.within(.milliseconds(100)) { await never() } == nil)
        #expect(ContinuousClock.now - start < .seconds(10))
    }

    @Test func anAnswerInTimeIsKept() async {
        #expect(await IntelligenceSearch.within(.seconds(10)) { 7 } == 7)
    }

    @Test func cancellingEndsTheWait() async {
        let start = ContinuousClock.now
        let reading = Task { await IntelligenceSearch.within(.seconds(15)) { await never() } }
        try? await Task.sleep(for: .milliseconds(50))
        reading.cancel()
        #expect(await reading.value == nil)
        #expect(ContinuousClock.now - start < .seconds(10))
    }
}
