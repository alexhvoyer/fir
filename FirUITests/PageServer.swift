import Foundation
import Network

/// Serves numbered test pages on 127.0.0.1, so the smoke tests need no network and load no real site.
/// `/a` is a page titled "Page a" whose heading reads "Fir test page a". A form sent to `/moved-a` is
/// redirected to `/a`, as sign-ins do.
final class PageServer: @unchecked Sendable {
    static let shared = try! PageServer()

    private let listener: NWListener
    let port: UInt16

    /// Pages served so far, by name.
    private(set) var served: [String: Int] = [:]
    private let lock = NSLock()

    /// While set, `/down-a` gets no answer, as offline; `/held-a` never does.
    var isDown = false

    func count(_ page: String) -> Int { lock.withLock { served[page, default: 0] } }

    private init() throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { if case .ready = $0 { ready.signal() } }
        listener.newConnectionHandler = { Self.serve($0) }
        listener.start(queue: .global())
        _ = ready.wait(timeout: .now() + 5)
        port = listener.port?.rawValue ?? 0
    }

    func url(_ page: String) -> String { "http://127.0.0.1:\(port)/\(page)" }

    private static func serve(_ connection: NWConnection) {
        connection.start(queue: .global())
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, _, _ in
            let request = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            let path = request.split(separator: " ").dropFirst().first.map(String.init) ?? "/"
            let name = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            shared.lock.withLock { shared.served[name, default: 0] += 1 }
            // localhost is another site than 127.0.0.1, for tests of what a pinned tab does with links.
            if name.hasPrefix("held-") { return }
            if name.hasPrefix("down-"), shared.isDown { return connection.cancel() }
            if request.hasPrefix("POST"), name.hasPrefix("moved-") {
                let answer = "HTTP/1.1 303 See Other\r\nLocation: /\(name.dropFirst(6))\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
                connection.send(content: Data(answer.utf8), completion: .contentProcessed { _ in connection.cancel() })
                return
            }
            let link = name.hasPrefix("site-")
                ? "<p><a href=\"http://localhost:\(PageServer.shared.port)/\(name)-elsewhere\">Other site</a></p>"
                : name.hasPrefix("maps-") ? "<p><a href=\"https://maps.apple.com/?q=Fir\">Maps here</a></p>"
                + "<p><a target=\"_blank\" href=\"https://maps.apple.com/?q=Fir\">Maps in a tab</a></p>" : ""
            // As tall as the screen with the field at its end, as chat pages are.
            let chat = name.hasPrefix("chat-")
            let style = chat ? "body{margin:0;height:100dvh;display:flex;flex-direction:column;justify-content:space-between}" : ""
            // Long enough to scroll, so the bar can collapse as on a real page.
            let content = chat ? "<textarea aria-label=\"Message\"></textarea>"
                : String(repeating: "<p>Line of text.</p>", count: 80)
            let body = """
                <!doctype html><html><head><meta name="viewport" content="width=device-width">
                <title>Page \(name)</title><style>\(style)</style></head>
                <body><h1>Fir test page \(name)</h1>\(link)\(content)</body></html>
                """
            let response = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\n"
                + (name.hasPrefix("down-") ? "Cache-Control: no-store\r\n" : "")
                + "Content-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n" + body
            connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in connection.cancel() })
        }
    }
}
