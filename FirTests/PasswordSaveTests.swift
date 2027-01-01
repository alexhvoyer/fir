import MozillaAppServices
import Testing
import WebKit
@testable import Fir

/// Which password Fir asks to save, and that a page can't raise the question by itself.
@MainActor @Suite struct PasswordSaveTests {
    struct Form: Sendable {
        /// Autocomplete and value of each password field, in the page's order.
        let fields: [[String]]
        let password: String
        var replaced: String?
    }

    @Test(arguments: [
        Form(fields: [["", "one"]], password: "one"),
        Form(fields: [["new-password", "one"], ["new-password", "one"]], password: "one"),
        Form(fields: [["", "old"], ["", "new"], ["", "new"]], password: "new", replaced: "old"),
        Form(fields: [["current-password", "old"], ["new-password", "new"]], password: "new", replaced: "old"),
        Form(fields: [["", "old"], ["", "new"]], password: "new", replaced: "old"),
        Form(fields: [["", "new"], ["current-password", "old"]], password: "new", replaced: "old"),
    ])
    func picksTheNewPassword(form: Form) async throws {
        let inputs = form.fields.map { #"<input type="password" autocomplete="\#($0[0])" value="\#($0[1])">"# }.joined()
        let webView = try await page(#"<form><input type="text" value="me">\#(inputs)</form>"#)
        let login = try #require(try await webView.callAsyncJavaScript(
            "return window.__zenLogin(document)", in: nil, contentWorld: PasswordAutofill.world) as? [String: Any])
        #expect(login["username"] as? String == "me")
        #expect(login["password"] as? String == form.password)
        #expect(login["replaced"] as? String == form.replaced)
    }

    @Test func aScriptedSubmitAsksNothing() async throws {
        let messages = Messages()
        let webView = try await page(#"<form><input type="text" value="me"><input type="password" value="junk"><button>Go</button></form>"#,
                                     messages: messages)
        _ = try await webView.evaluateJavaScript("""
            const form = document.querySelector('form');
            form.addEventListener('submit', (e) => e.preventDefault());
            form.dispatchEvent(new Event('submit', { cancelable: true }));
            form.requestSubmit();
            document.querySelector('button').click();
            document.querySelector('input[type=password]').dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }));
            true
            """)
        try await Task.sleep(for: .milliseconds(300))
        #expect(messages.types.filter { $0 == "submit" }.isEmpty)
    }

    /// `execCommand` makes a trusted input event. In the page's own load handler: scripts run from here count as a tap.
    @Test func typingByScriptAsksNothing() async throws {
        let messages = Messages()
        let webView = try await page(#"""
            <form onsubmit="return false"><input type="text" value="me"><input type="password"></form>
            <script>onload = () => {
                const field = document.querySelector('input[type=password]');
                let trusted = false;
                field.addEventListener('input', (e) => { trusted = e.isTrusted; });
                field.focus();
                document.execCommand('insertText', false, 'junk');
                document.title = `${field.value} ${trusted}`;
                document.querySelector('form').requestSubmit();
            }</script>
            """#, messages: messages)
        #expect(try await webView.evaluateJavaScript("document.title") as? String == "junk true")
        try await Task.sleep(for: .milliseconds(300))
        #expect(messages.types.filter { $0 == "submit" }.isEmpty)
    }

    @Test func aChangedPasswordUpdatesItsLogin() throws {
        let logins = [login("me", "old"), login("other", "else")]
        let hidden = try #require(prompt("", "new", replaced: "old", logins))
        #expect(hidden.existing?.username == "me")
        #expect(hidden.username == "me")
        let shown = try #require(prompt("other", "new", replaced: "old", logins))
        #expect(shown.existing?.username == "other")
    }

    @Test func asksOnlyAboutWhatIsNotSaved() throws {
        let logins = [login("me", "old")]
        #expect(prompt("me", "old", replaced: nil, logins) == nil)
        #expect(prompt("", "old", replaced: nil, logins) == nil)
        let new = try #require(prompt("you", "secret", replaced: nil, logins))
        #expect(new.existing == nil)
        #expect(new.username == "you")
    }

    private func prompt(_ username: String, _ password: String, replaced: String?, _ logins: [Login]) -> PasswordAutofill.SavePrompt? {
        PasswordAutofill.prompt(origin: "https://a.test", username: username, password: password, replaced: replaced, logins: logins)
    }

    private func login(_ username: String, _ password: String) -> Login {
        Login(id: username, timesUsed: 0, timeCreated: 0, timeLastUsed: 0, timePasswordChanged: 0,
              timeLastBreachAlertDismissed: nil, origin: "https://a.test", httpRealm: nil, formActionOrigin: nil,
              usernameField: "", passwordField: "", password: password, username: username)
    }

    private final class Messages: NSObject, WKScriptMessageHandler {
        var types: [String] = []

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            if let type = (message.body as? [String: Any])?["type"] as? String { types.append(type) }
        }
    }

    private func page(_ html: String, messages: Messages? = nil) async throws -> WKWebView {
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        let controller = webView.configuration.userContentController
        controller.add(messages ?? Messages(), contentWorld: PasswordAutofill.world, name: "zenLogins")
        controller.addUserScript(PasswordAutofill.script)
        webView.loadHTMLString(html, baseURL: URL(string: "https://a.test"))
        for _ in 0..<100 {
            if !webView.isLoading, try await webView.evaluateJavaScript("document.readyState") as? String == "complete" {
                return webView
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw PageNotLoaded()
    }

    private struct PageNotLoaded: Error {}
}
