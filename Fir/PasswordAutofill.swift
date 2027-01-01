import MozillaAppServices
import SwiftUI
import WebKit

/// Finds sign-in forms in pages, offers saved logins over the keyboard, and asks to save new ones.
/// The page script runs in its own content world, so a page can neither call the handler nor read
/// it; the origin always comes from WebKit's frame info, never from the page.
@MainActor
@Observable
final class PasswordAutofill: NSObject {
    static let shared = PasswordAutofill()

    struct FillOffer {
        weak var webView: WKWebView?
        let frame: WKFrameInfo
        /// As `location.origin` spells it; the frame may hold another document by the time of the fill.
        let origin: String
        let host: String
        let logins: [Login]
    }

    struct SavePrompt: Identifiable {
        let id = UUID()
        let origin: String
        let username: String
        let password: String
        /// Set when the username is saved with another password: the prompt offers an update.
        let existing: Login?
    }

    private(set) var offer: FillOffer?
    var savePrompt: SavePrompt?
    /// Whether this page may raise a dialog now, and counts it against the page's few; set by the browser.
    @ObservationIgnored var mayAskToSave: @MainActor (WKWebView) -> Bool = { _ in false }
    @ObservationIgnored private var hideTask: Task<Void, Never>?
    @ObservationIgnored private var focusCount = 0
    /// The last submit already handled per origin, so a form posting twice asks once.
    @ObservationIgnored private var handled: [String: String] = [:]

    static let world = WKContentWorld.world(name: "ZenLogins")
    private static let handlerName = "zenLogins"

    /// Called once per web view.
    func attach(_ webView: WKWebView) {
        let controller = webView.configuration.userContentController
        controller.add(self, contentWorld: Self.world, name: Self.handlerName)
        controller.addUserScript(Self.script)
    }

    /// Fills the chosen login into the frame that asked, after Face ID or the passcode.
    func fill(_ login: Login) async {
        guard let offer, let webView = offer.webView else { return }
        if AppLock.isAvailable, !(await AppLock.authenticate(reason: String(localized: "Fill your password"))) { return }
        await Self.fill(username: login.username, password: login.password, origin: offer.origin,
                        in: webView, frame: offer.frame)
        self.offer = nil
        // Use counts sync to other devices; a private tab leaves none.
        if webView.configuration.websiteDataStore.isPersistent { Task.detached { PasswordStore.shared?.touch(login) } }
    }

    /// Fills only while the frame is still on `origin`: checked in the same call, since a frame keeps its
    /// identity when its page navigates to another site.
    static func fill(username: String, password: String, origin: String, in webView: WKWebView, frame: WKFrameInfo?) async {
        _ = try? await webView.callAsyncJavaScript(
            "if (location.origin === origin) window.__zenFill(username, password)",
            arguments: ["username": username, "password": password, "origin": origin],
            in: frame, contentWorld: world
        )
    }

    func save(_ prompt: SavePrompt) async {
        await Task.detached {
            if let existing = prompt.existing {
                PasswordStore.shared?.updatePassword(existing, to: prompt.password)
            } else {
                PasswordStore.shared?.add(origin: prompt.origin, formActionOrigin: nil,
                                          username: prompt.username, password: prompt.password)
            }
        }.value
    }

    /// Switched off in Settings: the bar raised before goes too, and a login read in flight is dropped.
    func offersTurnedOff() {
        focusCount += 1
        offer = nil
    }

    /// A new document has none of the fields the offer was for, and a page leaving sends no blur.
    func pageChanged(in webView: WKWebView) {
        guard offer?.webView === webView else { return }
        focusCount += 1
        offer = nil
    }

    // MARK: - Messages

    private static func documentOrigin(_ security: WKSecurityOrigin) -> String {
        let host = security.host.contains(":") ? "[\(security.host)]" : security.host
        let isDefault = security.port == 0 || security.port == (security.protocol == "https" ? 443 : 80)
        return isDefault ? "\(security.protocol)://\(host)" : "\(security.protocol)://\(host):\(security.port)"
    }

    private func received(_ body: [String: Any], frame: WKFrameInfo, webView: WKWebView?) {
        // Off for people who fill from another password manager through iOS AutoFill.
        guard UserDefaults.standard.bool(forKey: SettingsKey.offerPasswords, default: true) else {
            offer = nil
            return
        }
        let security = frame.securityOrigin
        // On plain http anyone on the network could read or rewrite the form, so saved logins stay out of it.
        guard security.protocol == "https", !security.host.isEmpty else { return }
        let origin = Self.documentOrigin(security)
        switch body["type"] as? String {
        case "focus":
            hideTask?.cancel()
            focusCount += 1
            let focus = focusCount
            Task {
                let logins = await Task.detached { PasswordStore.shared?.logins(for: origin) ?? [] }.value
                // The field lost focus during the read.
                guard focus == focusCount else { return }
                offer = logins.isEmpty ? nil : FillOffer(webView: webView, frame: frame, origin: Self.documentOrigin(security),
                                                         host: security.host, logins: logins)
            }
        case "blur":
            focusCount += 1
            // A moment's grace: focus moving to the next field of the same form shouldn't flicker the bar.
            hideTask?.cancel()
            hideTask = Task {
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
                offer = nil
            }
        case "submit":
            // Private tabs keep nothing, passwords included.
            guard let webView, webView.configuration.websiteDataStore.isPersistent,
                  let password = body["password"] as? String, !password.isEmpty else { return }
            let username = body["username"] as? String ?? ""
            let replaced = body["replaced"] as? String
            let fingerprint = "\(username)\u{0}\(password)"
            guard handled[origin] != fingerprint else { return }
            handled[origin] = fingerprint
            Task {
                let logins = await Task.detached { PasswordStore.shared?.logins(for: origin) ?? [] }.value
                // One question at a time: a second would change the login under a tap on Save.
                guard let prompt = Self.prompt(origin: origin, username: username, password: password, replaced: replaced,
                                               logins: logins),
                      savePrompt == nil, mayAskToSave(webView) else { return }
                savePrompt = prompt
            }
        default:
            break
        }
    }

    /// What to ask after a submit; nil when the login is already saved. `replaced` is the old password on a
    /// change-password page, which often doesn't show the username.
    static func prompt(origin: String, username: String, password: String, replaced: String?, logins: [Login]) -> SavePrompt? {
        // A second step that shows only the password field: this login is already saved.
        if username.isEmpty, logins.contains(where: { $0.password == password }) { return nil }
        let existing = logins.first { $0.username == username && !username.isEmpty }
            ?? logins.first { $0.password == replaced }
            ?? logins.first { $0.username == username }
        if existing?.password == password { return nil }
        return SavePrompt(origin: origin, username: existing?.username ?? username, password: password, existing: existing)
    }

    // MARK: - Page script

    /// Watches focus on sign-in fields and form submits; `__zenFill` fills the last focused form, `__zenLogin`
    /// reads a filled one.
    static let script = WKUserScript(source: """
        (() => {
          if (window.__zenFill) return;
          const post = (m) => window.webkit.messageHandlers.zenLogins.postMessage(m);
          const textTypes = ['text', 'email', 'tel', ''];
          const visible = (el) => el.getClientRects().length > 0;
          const isPassword = (el) => el instanceof HTMLInputElement && el.type === 'password';
          const isText = (el) => el instanceof HTMLInputElement && textTypes.includes(el.type);
          const inputsOf = (el) => [...(el.form || document).querySelectorAll('input')].filter(visible);
          const usernameFor = (pw) => {
            const inputs = inputsOf(pw);
            for (let i = inputs.indexOf(pw) - 1; i >= 0; i--) if (isText(inputs[i])) return inputs[i];
            return null;
          };
          const passwordFor = (field) => {
            const inputs = inputsOf(field);
            return inputs.slice(inputs.indexOf(field) + 1).find(isPassword) || null;
          };
          const isUsername = (el) => isText(el) &&
            (passwordFor(el) !== null || /username|email/.test(el.autocomplete || ''));
          let focused = null;
          document.addEventListener('focusin', (e) => {
            const el = e.target;
            if (isPassword(el) || isUsername(el)) { focused = el; post({ type: 'focus' }); }
          }, true);
          document.addEventListener('focusout', (e) => {
            if (e.target === focused) post({ type: 'blur' });
          }, true);
          const set = (el, value) => {
            if (!el) return;
            Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(el, value);
            el.dispatchEvent(new Event('input', { bubbles: true }));
            el.dispatchEvent(new Event('change', { bubbles: true }));
          };
          window.__zenFill = (username, password) => {
            const el = focused && focused.isConnected ? focused : document.querySelector('input[type=password]');
            if (!el) return;
            const pw = isPassword(el) ? el : passwordFor(el);
            const user = isPassword(el) ? usernameFor(el) : el;
            set(user, username);
            set(pw, password);
          };
          // With several passwords filled in, the new one: typed twice, marked as new, or after the current one.
          const passwordToSave = (filled) => {
            if (filled.length < 2) return filled[0];
            const marked = (p, hint) => (p.autocomplete || '').includes(hint);
            const notCurrent = filled.filter((p) => !marked(p, 'current-password'));
            return filled.find((p, i) => filled.slice(i + 1).some((q) => q.value === p.value))
              || filled.find((p) => marked(p, 'new-password'))
              || (notCurrent.length === 1 ? notCurrent[0] : filled[1]);
          };
          window.__zenLogin = (scope) => {
            const filled = [...(scope || document).querySelectorAll('input[type=password]')].filter((p) => p.value);
            const pw = passwordToSave(filled);
            if (!pw) return null;
            const user = usernameFor(pw);
            const old = filled.find((p) => p.value !== pw.value);
            return { username: user ? user.value : '', password: pw.value, replaced: old ? old.value : null };
          };
          // A page can submit from a timer. One question per tap or key, which a script can't fake.
          let lastInput = -Infinity;
          // Typing by script (execCommand) is a trusted input too: it counts only with the user's own activation,
          // and once a question was asked, not before the next tap or key.
          let asked = false;
          for (const type of ['click', 'touchend', 'keydown', 'input']) {
            document.addEventListener(type, (e) => {
              if (!e.isTrusted || type === 'input' && (asked || !navigator.userActivation.isActive)) return;
              if (type !== 'input') asked = false;
              lastInput = performance.now();
            }, true);
          }
          const capture = (scope) => {
            if (performance.now() - lastInput > 10000) return;
            const login = window.__zenLogin(scope);
            if (!login) return;
            lastInput = -Infinity;
            asked = true;
            post({ type: 'submit', ...login });
          };
          document.addEventListener('submit', (e) => capture(e.target), true);
          document.addEventListener('click', (e) => {
            if (!e.isTrusted) return;
            // Only buttons that submit: a show-password toggle (type=button) saved a half-typed password.
            const button = e.target.closest && e.target.closest('button:not([type]), button[type=submit], input[type=submit]');
            if (button) capture(button.form || document);
          }, true);
          document.addEventListener('keydown', (e) => {
            if (e.isTrusted && e.key === 'Enter' && e.target instanceof HTMLInputElement) capture(e.target.form || document);
          }, true);
        })();
        """, injectionTime: .atDocumentEnd, forMainFrameOnly: false, in: world)
}

extension PasswordAutofill: WKScriptMessageHandler {
    nonisolated func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            guard let body = message.body as? [String: Any] else { return }
            received(body, frame: message.frameInfo, webView: message.webView)
        }
    }
}

/// Over the keyboard while a sign-in field of a site with saved logins is focused.
struct PasswordFillBar: View {
    let autofill: PasswordAutofill
    let webView: WKWebView

    var body: some View {
        if let offer = autofill.offer, offer.webView === webView, let first = offer.logins.first {
            HStack(spacing: 10) {
                Image(systemName: "key.fill").foregroundStyle(.secondary)
                Button { Task { await autofill.fill(first) } } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(first.username.isEmpty ? String(localized: "Saved password") : first.username).lineLimit(1)
                        Text(offer.host).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if offer.logins.count > 1 {
                    Menu {
                        ForEach(offer.logins, id: \.id) { login in
                            Button(login.username.isEmpty ? String(localized: "Saved password") : login.username) {
                                Task { await autofill.fill(login) }
                            }
                        }
                    } label: {
                        Image(systemName: "chevron.up.chevron.down").frame(width: 36, height: 36)
                    }
                }
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 16)
            .frame(height: 52)
            .glassEffect(.regular.interactive(), in: .capsule)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
