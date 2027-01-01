import Testing
@testable import Fir

/// A long text goes to the translator in parts and comes back whole.
@Suite struct PageTranslatorTests {
    @Test func piecesJoinBackIntoTheText() {
        let text = String(repeating: "One sentence here.  Another one follows!\n", count: 300)
        let pieces = PageTranslator.pieces(of: text)
        #expect(pieces.count > 1)
        #expect(pieces.allSatisfy { !$0.isEmpty && $0.count <= 4000 })
        #expect(pieces.joined() == text)
    }

    @Test func aShortTextIsOnePiece() {
        #expect(PageTranslator.pieces(of: "Short. Text.") == ["Short. Text."])
    }

    @Test func aTextWithoutSentencesIsCutAtTheLimit() {
        let pieces = PageTranslator.pieces(of: String(repeating: "a", count: 25), limit: 10)
        #expect(pieces.map(\.count) == [10, 10, 5])
    }

    @Test func spaceAroundAPieceStays() {
        #expect(PageTranslator.replacingWords(of: " Eins. \n", with: "One.") == " One. \n")
        #expect(PageTranslator.replacingWords(of: " \n", with: "One.") == " \n")
    }
}
