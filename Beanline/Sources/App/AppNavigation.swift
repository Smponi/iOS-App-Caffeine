import Observation

/// Where the app should go, requested from outside the view hierarchy: App Intents (the
/// "Getränk wählen" control, the Action button) and URLs.
enum AppRoute: Hashable, Sendable {
    case now, history, pour
}

/// Hands a route from an intent to the UI. Intents may run before the scene exists (a cold
/// launch from Control Center), so the request waits here until ``RootView`` takes it.
@Observable
@MainActor
final class AppNavigation {
    static let shared = AppNavigation()

    private(set) var pending: AppRoute?

    func request(_ route: AppRoute) {
        pending = route
    }

    /// Returns the pending route once.
    func take() -> AppRoute? {
        defer { pending = nil }
        return pending
    }
}
