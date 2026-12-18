import CaffeineModel
import Foundation
import Observation

/// Appearance preference. Raw values are persisted (shared with the V1 `colorScheme` key).
public enum AppearancePreference: String, CaseIterable, Identifiable, Sendable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    public var id: String { rawValue }
}

/// Metabolism speed = caffeine half-life (REDESIGN § 5.5).
public enum Metabolism: Int, CaseIterable, Identifiable, Sendable {
    case fast = 3
    case normal = 5
    case slow = 7

    public var id: Int { rawValue }
    public var halfLifeHours: Double { Double(rawValue) }

    public init(halfLifeHours: Double) {
        self = Metabolism.allCases.min { abs($0.halfLifeHours - halfLifeHours) < abs($1.halfLifeHours - halfLifeHours) } ?? .normal
    }
}

/// Typed keys for the App Group defaults. Keys of V1 settings keep their old names so the
/// one-time import from `UserDefaults.standard` is a plain copy.
public enum SettingsKey {
    public static let dailyLimitMg = "dailyLimitMg"
    public static let halfLifeHours = "halfLifeHours"
    public static let sleepThresholdMg = "sleepThresholdMg"
    public static let bedtimeMinutes = "bedtimeMinutes"
    public static let hapticsEnabled = "hapticFeedbackEnabled"
    public static let appearance = "colorScheme"
    public static let hasCompletedOnboarding = "hasCompletedOnboarding"
    public static let deadlineReminderEnabled = "deadlineReminderEnabled"
    public static let sleepCheckReminderEnabled = "sleepCheckReminderEnabled"
    public static let trackingReminderEnabled = "trackingReminderEnabled"
    public static let healthWriteCaffeine = "healthWriteCaffeine"
    public static let healthReadSleep = "healthReadSleep"
    public static let didImportLegacySettings = "didImportLegacySettings"
    public static let didSeedDefaultDrinks = "didSeedDefaultDrinks"

    /// V1 key, read once during the import.
    static let legacyRemindersEnabled = "remindersEnabled"
}

/// Immutable, `Sendable` view of the settings for widgets, intents and background work.
public struct SettingsSnapshot: Hashable, Sendable {
    public static let defaultDailyLimitMg = 400
    public static let dailyLimitRange = 0...1000

    public var dailyLimitMg: Int
    public var halfLifeHours: Double
    public var sleepThresholdMg: Int
    public var bedtime: Bedtime
    public var hapticsEnabled: Bool

    public init(
        dailyLimitMg: Int = SettingsSnapshot.defaultDailyLimitMg,
        halfLifeHours: Double = Metabolism.normal.halfLifeHours,
        sleepThresholdMg: Int = Int(SleepForecast.defaultThreshold),
        bedtime: Bedtime = .default,
        hapticsEnabled: Bool = true
    ) {
        self.dailyLimitMg = dailyLimitMg
        self.halfLifeHours = halfLifeHours
        self.sleepThresholdMg = sleepThresholdMg
        self.bedtime = bedtime
        self.hapticsEnabled = hapticsEnabled
    }

    public var curve: CaffeineCurve { CaffeineCurve(halfLifeHours: halfLifeHours) }
    public var forecast: SleepForecast { SleepForecast(curve: curve, threshold: Double(sleepThresholdMg)) }

    /// Reads the current values from `defaults` (App Group defaults by default).
    public static func current(_ defaults: UserDefaults = AppGroup.userDefaults) -> SettingsSnapshot {
        let store = SettingsReader(defaults: defaults)
        return SettingsSnapshot(
            dailyLimitMg: store.dailyLimitMg,
            halfLifeHours: store.halfLifeHours,
            sleepThresholdMg: store.sleepThresholdMg,
            bedtime: store.bedtime,
            hapticsEnabled: store.bool(SettingsKey.hapticsEnabled, default: true)
        )
    }
}

/// Typed, validated reads from user defaults.
struct SettingsReader {
    let defaults: UserDefaults

    func int(_ key: String, default value: Int) -> Int {
        defaults.object(forKey: key) == nil ? value : defaults.integer(forKey: key)
    }

    func double(_ key: String, default value: Double) -> Double {
        defaults.object(forKey: key) == nil ? value : defaults.double(forKey: key)
    }

    func bool(_ key: String, default value: Bool) -> Bool {
        defaults.object(forKey: key) == nil ? value : defaults.bool(forKey: key)
    }

    var dailyLimitMg: Int {
        let value = int(SettingsKey.dailyLimitMg, default: SettingsSnapshot.defaultDailyLimitMg)
        return min(max(value, SettingsSnapshot.dailyLimitRange.lowerBound), SettingsSnapshot.dailyLimitRange.upperBound)
    }

    var halfLifeHours: Double {
        let value = double(SettingsKey.halfLifeHours, default: Metabolism.normal.halfLifeHours)
        return CaffeineCurve(halfLifeHours: value).halfLife / 3600
    }

    var sleepThresholdMg: Int {
        min(max(int(SettingsKey.sleepThresholdMg, default: Int(SleepForecast.defaultThreshold)), 10), 150)
    }

    var bedtime: Bedtime {
        Bedtime(minutesAfterMidnight: int(SettingsKey.bedtimeMinutes, default: Bedtime.default.minutesAfterMidnight))
    }
}

/// Observable settings for SwiftUI, backed by the App Group defaults.
///
/// Every write goes straight to `UserDefaults`, which widgets and intents read through
/// ``SettingsSnapshot/current(_:)``.
@Observable
@MainActor
public final class SettingsStore {
    @ObservationIgnored private let defaults: UserDefaults

    public var dailyLimitMg: Int { didSet { write(dailyLimitMg, SettingsKey.dailyLimitMg) } }
    public var metabolism: Metabolism { didSet { write(metabolism.halfLifeHours, SettingsKey.halfLifeHours) } }
    public var sleepThresholdMg: Int { didSet { write(sleepThresholdMg, SettingsKey.sleepThresholdMg) } }
    public var bedtime: Bedtime { didSet { write(bedtime.minutesAfterMidnight, SettingsKey.bedtimeMinutes) } }
    public var hapticsEnabled: Bool { didSet { write(hapticsEnabled, SettingsKey.hapticsEnabled) } }
    public var appearance: AppearancePreference { didSet { write(appearance.rawValue, SettingsKey.appearance) } }
    public var hasCompletedOnboarding: Bool { didSet { write(hasCompletedOnboarding, SettingsKey.hasCompletedOnboarding) } }
    public var deadlineReminderEnabled: Bool { didSet { write(deadlineReminderEnabled, SettingsKey.deadlineReminderEnabled) } }
    public var sleepCheckReminderEnabled: Bool { didSet { write(sleepCheckReminderEnabled, SettingsKey.sleepCheckReminderEnabled) } }
    public var trackingReminderEnabled: Bool { didSet { write(trackingReminderEnabled, SettingsKey.trackingReminderEnabled) } }
    public var healthWriteCaffeine: Bool { didSet { write(healthWriteCaffeine, SettingsKey.healthWriteCaffeine) } }
    public var healthReadSleep: Bool { didSet { write(healthReadSleep, SettingsKey.healthReadSleep) } }

    public init(defaults: UserDefaults = AppGroup.userDefaults) {
        self.defaults = defaults
        let reader = SettingsReader(defaults: defaults)
        dailyLimitMg = reader.dailyLimitMg
        metabolism = Metabolism(halfLifeHours: reader.halfLifeHours)
        sleepThresholdMg = reader.sleepThresholdMg
        bedtime = reader.bedtime
        hapticsEnabled = reader.bool(SettingsKey.hapticsEnabled, default: true)
        appearance = AppearancePreference(rawValue: defaults.string(forKey: SettingsKey.appearance) ?? "") ?? .system
        hasCompletedOnboarding = reader.bool(SettingsKey.hasCompletedOnboarding, default: false)
        deadlineReminderEnabled = reader.bool(SettingsKey.deadlineReminderEnabled, default: false)
        sleepCheckReminderEnabled = reader.bool(SettingsKey.sleepCheckReminderEnabled, default: false)
        trackingReminderEnabled = reader.bool(SettingsKey.trackingReminderEnabled, default: false)
        healthWriteCaffeine = reader.bool(SettingsKey.healthWriteCaffeine, default: false)
        healthReadSleep = reader.bool(SettingsKey.healthReadSleep, default: false)
    }

    public var snapshot: SettingsSnapshot {
        SettingsSnapshot(
            dailyLimitMg: dailyLimitMg,
            halfLifeHours: metabolism.halfLifeHours,
            sleepThresholdMg: sleepThresholdMg,
            bedtime: bedtime,
            hapticsEnabled: hapticsEnabled
        )
    }

    /// `true` if any reminder is switched on.
    public var anyReminderEnabled: Bool {
        deadlineReminderEnabled || sleepCheckReminderEnabled || trackingReminderEnabled
    }

    private func write(_ value: Any, _ key: String) {
        defaults.set(value, forKey: key)
    }
}

// MARK: - One-time import of V1 settings

public enum LegacySettingsImporter {
    /// Copies the V1 `@AppStorage` values from `UserDefaults.standard` into the App Group
    /// defaults once. Safe to call on every launch.
    public static func importIfNeeded(
        from legacy: UserDefaults = .standard,
        into shared: UserDefaults = AppGroup.userDefaults
    ) {
        guard legacy !== shared, !shared.bool(forKey: SettingsKey.didImportLegacySettings) else { return }
        defer { shared.set(true, forKey: SettingsKey.didImportLegacySettings) }

        for key in [SettingsKey.dailyLimitMg, SettingsKey.hapticsEnabled, SettingsKey.appearance, SettingsKey.hasCompletedOnboarding]
        where shared.object(forKey: key) == nil {
            if let value = legacy.object(forKey: key) { shared.set(value, forKey: key) }
        }
        // V1 had one reminder switch; it maps to the morning sleep check.
        if shared.object(forKey: SettingsKey.sleepCheckReminderEnabled) == nil,
           legacy.object(forKey: SettingsKey.legacyRemindersEnabled) != nil {
            shared.set(legacy.bool(forKey: SettingsKey.legacyRemindersEnabled), forKey: SettingsKey.sleepCheckReminderEnabled)
        }
        Log.settings.info("Imported legacy settings into the App Group defaults.")
    }
}
