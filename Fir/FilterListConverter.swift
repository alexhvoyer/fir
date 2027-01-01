import Foundation

/// Turns Adblock Plus filter lists (EasyList, EasyPrivacy) into WebKit content-blocker rules.
/// Covers the common subset: host and path patterns with type, party and domain options, site
/// exceptions, and element hiding. Rules WebKit can't express are skipped, not approximated.
enum FilterListConverter {
    /// Bumped when the same lists convert to other rules, so rules compiled earlier are built again.
    static let version = 2

    struct Output {
        var hiding: [[String: Any]] = []
        var hidingExceptions: [[String: Any]] = []
        var network: [[String: Any]] = []
        var exceptions: [[String: Any]] = []

        /// `ignore-previous-rules` undoes every rule listed before it, so what only undoes hiding comes before
        /// the network rules.
        func rules(includeHiding: Bool) -> [[String: Any]] {
            (includeHiding ? hiding + hidingExceptions : []) + network + exceptions
        }
    }

    static func convert(_ lists: [String]) -> Output {
        var output = Output()
        var genericSelectors: [String] = []
        var siteSelectors: [String: [String]] = [:]
        for list in lists {
            for line in list.split(whereSeparator: \.isNewline) {
                // The longest real filters are about 12 KB; a far longer line is a regex WebKit may choke on.
                guard line.utf8.count <= 32_768 else { continue }
                let line = line.trimmingCharacters(in: .whitespaces)
                if line.isEmpty || line.hasPrefix("!") || line.hasPrefix("[") { continue }
                if let range = line.range(of: "##") {
                    // WebKit rejects a whole list over one domain that isn't lowercase.
                    let domains = String(line[..<range.lowerBound]).lowercased()
                    let selector = String(line[range.upperBound...])
                    guard isPlainSelector(selector), !domains.contains("#") else { continue }
                    if domains.isEmpty {
                        genericSelectors.append(selector)
                    } else {
                        let sites = domains.split(separator: ",").map(String.init)
                        // Exclusions (`~site`) can't narrow a list-wide rule here; skip those.
                        guard sites.allSatisfy({ !$0.hasPrefix("~") && isASCII($0) }) else { continue }
                        siteSelectors[sites.sorted().joined(separator: ","), default: []].append(selector)
                    }
                } else if line.contains("#@#") || line.contains("#?#") || line.contains("#$#") || line.contains("#%#") {
                    continue
                } else {
                    addNetworkRules(line, to: &output)
                }
            }
        }
        // Large selector lists in one rule are fine for WebKit; chunks keep one bad selector's damage small.
        for chunk in stride(from: 0, to: genericSelectors.count, by: 250) {
            let selectors = genericSelectors[chunk..<min(chunk + 250, genericSelectors.count)]
            output.hiding.append(hide(selectors.joined(separator: ", "), domains: nil))
        }
        for (sites, selectors) in siteSelectors {
            output.hiding.append(hide(selectors.joined(separator: ", "), domains: sites.split(separator: ",").map { "*\($0)" }))
        }
        return output
    }

    private static func hide(_ selector: String, domains: [String]?) -> [String: Any] {
        var trigger: [String: Any] = ["url-filter": ".*"]
        if let domains { trigger["if-domain"] = domains }
        return ["trigger": trigger, "action": ["type": "css-display-none", "selector": selector]]
    }

    /// Extended syntax (procedural selectors) isn't CSS; one such selector fails the whole list.
    private static func isPlainSelector(_ selector: String) -> Bool {
        let extended = [":-abp-", ":has", ":contains", ":xpath", ":matches-", ":upward", ":remove", ":style",
                        ":nth-ancestor", ":min-text", ":watch-attr", "[-ext-", ":others", ":if"]
        // Nor are uBlock's scriptlets, HTML filters and styles (`.ad { height: 0 }`): each sinks the selectors it
        // shares a rule with.
        return !selector.isEmpty && isASCII(selector) && !selector.hasPrefix("+js(") && !selector.hasPrefix("^")
            && !selector.contains("{") && !extended.contains { selector.contains($0) }
    }

    private static func isASCII(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy(\.isASCII)
    }

    private static let resourceTypes: [String: String] = [
        "script": "script", "image": "image", "stylesheet": "style-sheet", "font": "font", "media": "media",
        "xmlhttprequest": "raw", "websocket": "raw", "ping": "ping", "other": "other", "popup": "popup",
        "subdocument": "child-document",
    ]
    /// All but the page itself: a filter blocks what pages load, and blocked tapped links that pass a click tracker.
    private static let defaultTypes = ["child-document", "csp-report", "font", "image", "media", "other", "ping", "popup",
                                       "raw", "script", "style-sheet", "svg-document"]

    private static func addNetworkRules(_ line: String, to output: inout Output) {
        var text = Substring(line)
        let isException = text.hasPrefix("@@")
        if isException { text = text.dropFirst(2) }
        var options: [Substring] = []
        if let dollar = text.lastIndex(of: "$"), !text[text.index(after: dollar)...].contains("/") {
            options = text[text.index(after: dollar)...].split(separator: ",")
            text = text[..<dollar]
        }
        // Regex filters use syntax WebKit's url-filter doesn't support.
        if text.hasPrefix("/") && text.hasSuffix("/") && text.count > 2 { return }

        var trigger: [String: Any] = [:]
        var types: Set<String> = []
        var allowsPage = false, showsHidden = false, includesPage = false
        for option in options {
            let option = option.lowercased()
            switch option {
            case "third-party", "3p": trigger["load-type"] = ["third-party"]
            case "~third-party", "1p", "first-party": trigger["load-type"] = ["first-party"]
            case "document": allowsPage = true
            case "elemhide", "ehide": showsHidden = true
            // Lists of malicious sites name the page itself this way.
            case "all": includesPage = true
            case "match-case", "important": continue
            default:
                if option.hasPrefix("domain=") {
                    let domains = option.dropFirst("domain=".count).split(separator: "|")
                    let positive = domains.filter { !$0.hasPrefix("~") }.map { "*\($0)" }
                    let negative = domains.filter { $0.hasPrefix("~") }.map { "*\($0.dropFirst())" }
                    guard (positive + negative).allSatisfy(isASCII) else { return }
                    // WebKit takes one of the two lists per rule.
                    if !positive.isEmpty { trigger["if-domain"] = positive } else if !negative.isEmpty { trigger["unless-domain"] = negative }
                } else if let type = resourceTypes[option] {
                    types.insert(type)
                } else {
                    // Negated types, redirects, CSP and other options WebKit can't express.
                    return
                }
            }
        }
        guard let filter = urlFilter(String(text)) else { return }

        if allowsPage || showsHidden {
            // Blocking whole pages isn't wanted; an exception leaves alone the pages whose own address matches.
            // WebKit takes one condition per rule, so none can also name domains.
            guard isException else { return }
            if trigger["if-domain"] == nil, trigger["unless-domain"] == nil {
                let rule: [String: Any] = ["trigger": ["url-filter": ".*", "if-top-url": [filter]], "action": ["type": "ignore-previous-rules"]]
                if allowsPage { output.exceptions.append(rule) } else { output.hidingExceptions.append(rule) }
            }
            if types.isEmpty { return }
        }
        trigger["url-filter"] = filter
        trigger["resource-type"] = (types.isEmpty ? defaultTypes : types.sorted()) + (includesPage ? ["top-document"] : [])
        let rule: [String: Any] = ["trigger": trigger, "action": ["type": isException ? "ignore-previous-rules" : "block"]]
        if isException { output.exceptions.append(rule) } else { output.network.append(rule) }
    }

    /// ABP pattern to WebKit's regex subset (no alternation): `||` anchors a host, `^` a separator.
    private static func urlFilter(_ pattern: String) -> String? {
        var pattern = Substring(pattern)
        var regex = ""
        if pattern.hasPrefix("||") {
            regex = "^[^:]+://+([^:/]+\\.)?"
            pattern = pattern.dropFirst(2)
        } else if pattern.hasPrefix("|") {
            regex = "^"
            pattern = pattern.dropFirst()
        }
        let isHost = regex.hasPrefix("^[^:]") && !pattern.contains("/")
        var anchoredEnd = false
        if pattern.hasSuffix("|") {
            anchoredEnd = true
            pattern = pattern.dropLast()
        }
        let body = pattern.trimmingCharacters(in: CharacterSet(charactersIn: "*"))
        guard body.count >= 3, isASCII(body) else { return nil }
        // Counted once: a substring counts by walking, which per character made a long line take hours.
        let last = pattern.count - 1
        for (index, char) in pattern.enumerated() {
            switch char {
            case "*": regex += ".*"
            // A trailing separator also matches the end of the URL, which WebKit can't say without
            // alternation; after a bare host, a URL always continues with `/` or `:port`.
            case "^":
                if index < last { regex += "[/:?=&]" } else if isHost { regex += "[/:]" }
            case ".", "+", "?", "(", ")", "[", "]", "{", "}", "\\", "$", "|": regex += "\\\(char)"
            default: regex.append(char)
            }
        }
        if anchoredEnd { regex += "$" }
        return regex
    }

    static func json(_ rules: [[String: Any]]) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: rules) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
