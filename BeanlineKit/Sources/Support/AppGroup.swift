import Foundation
import os

/// The App Group shared by the app, its widgets, intents and the Live Activity.
///
/// The identifier is not hard-coded: it is derived from the bundle ID in `Project.swift` and
/// written into every target's Info.plist (`BeanlineAppGroupIdentifier`), so it has exactly one
/// source of truth.
public enum AppGroup {
    public static let infoPlistKey = "BeanlineAppGroupIdentifier"

    /// `group.<bundle id>`, or `nil` in processes without the key (e.g. unit test runners).
    public static let identifier: String? = Bundle.main.object(forInfoDictionaryKey: infoPlistKey) as? String

    /// Root of the shared container, or `nil` if the entitlement is missing.
    public static var containerURL: URL? {
        guard let identifier else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }

    /// Shared user defaults. Falls back to `.standard` only where no App Group exists (tests).
    public static var userDefaults: UserDefaults {
        if let identifier, let defaults = UserDefaults(suiteName: identifier) {
            return defaults
        }
        Log.general.error("App Group user defaults unavailable; falling back to standard defaults.")
        return .standard
    }
}

/// Structured logging for all Beanline targets.
public enum Log {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "Beanline"

    public static let general = Logger(subsystem: subsystem, category: "general")
    public static let store = Logger(subsystem: subsystem, category: "store")
    public static let settings = Logger(subsystem: subsystem, category: "settings")
    public static let notifications = Logger(subsystem: subsystem, category: "notifications")
    public static let health = Logger(subsystem: subsystem, category: "health")
    public static let intents = Logger(subsystem: subsystem, category: "intents")
    public static let liveActivity = Logger(subsystem: subsystem, category: "liveactivity")
    public static let widgets = Logger(subsystem: subsystem, category: "widgets")
}

/// Anchor for the framework's resource bundle.
private final class BeanlineKitBundleToken {}

extension Bundle {
    /// The BeanlineKit framework bundle (string catalog, resources).
    public static let beanlineKit = Bundle(for: BeanlineKitBundleToken.self)
}

extension LocalizedStringResource.BundleDescription {
    /// Use for strings that live in BeanlineKit's string catalog.
    public static var beanlineKit: Self { .forClass(BeanlineKitBundleToken.self) }
}
