import AppIntents

/// What the controls ask for.
enum NewTabRequest {
    enum Kind { case search, tab, privateTab }

    @MainActor static let requests = PendingRequest<Kind>()
}

/// In both targets: the control names the intent, and the app runs it.
struct SearchIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Search"
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult {
        NewTabRequest.requests.send(.search)
        return .result()
    }
}

struct NewTabIntent: AppIntent {
    static let title: LocalizedStringResource = "New Tab"
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult {
        NewTabRequest.requests.send(.tab)
        return .result()
    }
}

struct NewPrivateTabIntent: AppIntent {
    static let title: LocalizedStringResource = "New Private Tab"
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult {
        NewTabRequest.requests.send(.privateTab)
        return .result()
    }
}
