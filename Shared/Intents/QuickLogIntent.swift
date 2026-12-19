import AppIntents
import BeanlineKit
import Foundation
import SwiftData

/// The one-tap button in widgets and the Live Activity.
///
/// Compiled into the app and the widget extension. As a `LiveActivityIntent` it always runs in
/// the app's process, so it can also start or update the Live Activity there. The drink is a
/// plain identifier (``DrinkChoice/id``) rather than an `AppEntity`: entity values encoded by
/// the extension are not resolvable by the app process.
struct QuickLogIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log a drink"
    static let description = IntentDescription("Logs a drink in Beanline with its usual amount.")
    static let isDiscoverable = false

    @Parameter(title: "Drink")
    var drinkID: String

    init() {}

    init(drinkID: String) {
        self.drinkID = drinkID
    }

    func perform() async throws -> some IntentResult {
        _ = try await IntentLogging.log(drinkID: drinkID)
        return .result()
    }
}

/// Logging shared by every intent: store, Health, widgets, reminders and – in the app's
/// process – the Live Activity.
enum IntentLogging {
    struct Outcome {
        let drinkName: String
        let status: NowStatus
    }

    static func log(drinkID: String) async throws -> Outcome {
        let container = try BeanlineStore.shared.get()
        let context = ModelContext(container)
        guard let choice = try BeanlineData.drink(id: drinkID, in: context) else { throw BeanlineIntentError.drinkNotFound }
        let settings = SettingsSnapshot.current()
        let now = Date.now
        let entry = BeanlineData.log(choice, at: now, dailyLimit: settings.dailyLimitMg, in: context)
        try context.save()

        if AppGroup.userDefaults.bool(forKey: SettingsKey.healthWriteCaffeine),
           let sampleID = try? await HealthBridge.shared.saveCaffeine(milligrams: entry.caffeineMg, at: now, entryID: entry.id) {
            entry.healthKitUUID = sampleID
            try? context.save()
        }

        await BeanlineData.didChange(container: container)
        #if BEANLINE_APP
        await LiveActivityController.shared.refresh(container: container, startIfNeeded: true)
        #endif
        Log.intents.info("Logged \(entry.caffeineMg) mg via intent.")
        return Outcome(drinkName: choice.name, status: try BeanlineData.status(now: now, settings: settings, in: context))
    }
}

enum BeanlineIntentError: Error, CustomLocalizedStringResourceConvertible {
    case drinkNotFound

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .drinkNotFound: "This drink doesn’t exist anymore."
        }
    }
}
