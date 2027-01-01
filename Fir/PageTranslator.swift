import NaturalLanguage
import SwiftUI
import Translation
import WebKit

/// Translates a page in place, as Safari does: the page's text nodes go through Apple's on-device
/// Translation in batches and are swapped for the result; Show Original puts them back.
enum PageTranslator {
    private static let world = WKContentWorld.world(name: "ZenTranslate")

    /// Visible text of the page, in document order; the nodes stay remembered for `apply`.
    @MainActor
    static func collect(from webView: WKWebView) async -> [String] {
        let script = """
            const skip = new Set(['SCRIPT', 'STYLE', 'NOSCRIPT', 'CODE', 'PRE', 'TEXTAREA', 'SVG']);
            const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, {
              acceptNode(node) {
                if (!/\\p{L}/u.test(node.nodeValue)) return NodeFilter.FILTER_REJECT;
                for (let el = node.parentElement; el; el = el.parentElement) {
                  if (skip.has(el.tagName.toUpperCase()) || el.isContentEditable) return NodeFilter.FILTER_REJECT;
                }
                return NodeFilter.FILTER_ACCEPT;
              }
            });
            const nodes = [];
            while (walker.nextNode() && nodes.length < 3000) nodes.push(walker.currentNode);
            window.__zenNodes = nodes;
            window.__zenOriginals = window.__zenOriginals || new Map();
            return nodes.map(n => n.nodeValue.trim());
            """
        return (try? await webView.callAsyncJavaScript(script, contentWorld: world) as? [String]) ?? []
    }

    /// Replaces node `index` with its translation, keeping the original's surrounding whitespace.
    @MainActor
    static func apply(_ translations: [(index: Int, text: String)], to webView: WKWebView) async {
        let pairs = translations.map { [$0.index as Any, $0.text] }
        _ = try? await webView.callAsyncJavaScript("""
            for (const [i, text] of pairs) {
              const node = window.__zenNodes && window.__zenNodes[i];
              if (!node) continue;
              if (!window.__zenOriginals.has(node)) window.__zenOriginals.set(node, node.nodeValue);
              const original = window.__zenOriginals.get(node);
              const lead = original.match(/^\\s*/)[0], tail = original.match(/\\s*$/)[0];
              node.nodeValue = lead + text + tail;
            }
            """, arguments: ["pairs": pairs], contentWorld: world)
    }

    @MainActor
    static func restore(_ webView: WKWebView) async {
        _ = try? await webView.callAsyncJavaScript("""
            if (window.__zenOriginals) for (const [node, text] of window.__zenOriginals) node.nodeValue = text;
            window.__zenOriginals = new Map();
            """, contentWorld: world)
    }

    /// The language people read: the system's first preferred one. Locale.current follows the app's own
    /// localizations, English only, so it would translate Russian pages into English.
    static var readerLanguage: Locale.Language {
        Locale.Language(identifier: Locale.preferredLanguages.first ?? "en")
    }

    /// The language picked in the page menu, stored as an identifier; empty means the iPhone's.
    static func target(_ stored: String) -> Locale.Language {
        stored.isEmpty ? readerLanguage : Locale.Language(identifier: stored)
    }

    /// The page's main language, guessed from its text; nil when there is too little to tell.
    @MainActor
    static func pageLanguage(_ webView: WKWebView) async -> Locale.Language? {
        // The page's own declaration first: guessing from text took Serbian Cyrillic for Russian.
        if let declared = try? await webView.evaluateJavaScript("document.documentElement.lang") as? String,
           let code = declared.split(separator: "-").first.map(String.init)?.lowercased(), code.count == 2 {
            return Locale.Language(identifier: code)
        }
        let sample = await collect(from: webView).joined(separator: " ").prefix(4000)
        guard let code = NLLanguageRecognizer.dominantLanguage(for: String(sample))?.rawValue, code != "und" else { return nil }
        return Locale.Language(identifier: code)
    }

    /// Runs inside `.translationTask`: the system asks to download the language there if needed.
    @MainActor
    static func translate(_ webView: WKWebView, with session: TranslationSession) async throws {
        let texts = await collect(from: webView)
        guard !texts.isEmpty else { return }
        let pieces = texts.enumerated().flatMap { node, text in Self.pieces(of: text).map { (node: node, text: $0) } }
        var translated = ""
        // Batches, so the top of the page turns over before the rest is done.
        for start in stride(from: 0, to: pieces.count, by: 80) {
            let range = start..<min(start + 80, pieces.count)
            let requests = range.map { TranslationSession.Request(sourceText: pieces[$0].text, clientIdentifier: String($0)) }
            let responses = try await session.translations(from: requests)
            let answers = Dictionary(responses.compactMap { response in
                response.clientIdentifier.flatMap(Int.init).map { ($0, response.targetText) }
            }) { first, _ in first }
            var done: [(index: Int, text: String)] = []
            for index in range {
                let piece = pieces[index]
                translated += answers[index].map { Self.replacingWords(of: piece.text, with: $0) } ?? piece.text
                // A node goes in whole, also when its last piece is in the next batch.
                guard index + 1 == pieces.count || pieces[index + 1].node != piece.node else { continue }
                done.append((piece.node, translated))
                translated = ""
            }
            await apply(done, to: webView)
        }
    }

    /// A long text cut after sentences into parts the translator takes in one go; joined, they are the text again.
    static func pieces(of text: String, limit: Int = 4000) -> [String] {
        guard text.count > limit else { return [text] }
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        let ends = tokenizer.tokens(for: text.startIndex..<text.endIndex).map(\.upperBound)
        var pieces: [String] = []
        var start = text.startIndex
        while let cut = text.index(start, offsetBy: limit, limitedBy: text.endIndex), cut < text.endIndex {
            let end = ends.last { $0 > start && $0 <= cut } ?? cut
            pieces.append(String(text[start..<end]))
            start = end
        }
        return pieces + [String(text[start...])]
    }

    /// Keeps the space around a piece, or its sentences would run into the next one's.
    static func replacingWords(of piece: String, with translation: String) -> String {
        guard let words = piece.range(of: piece.trimmingCharacters(in: .whitespacesAndNewlines)) else { return piece }
        return piece.replacingCharacters(in: words, with: translation.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
