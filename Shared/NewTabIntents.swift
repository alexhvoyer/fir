import AppIntents

/// What the controls and the widget ask for.
enum NewTabRequest {
    enum Kind { case search, tab, privateTab, voice }

    @MainActor static let requests = PendingRequest<Kind>()
}

/// In both targets: the control or widget names the intent, and the app runs it.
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

struct VoiceSearchIntent: AppIntent {
    static let title: LocalizedStringResource = "Voice Search"
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult {
        NewTabRequest.requests.send(.voice)
        return .result()
    }
}
