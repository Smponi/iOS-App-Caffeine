import AppIntents
import BeanlineKit
import Foundation
import SwiftData

/// Logs a favourite or any library drink – from Siri, Spotlight and Shortcuts.
struct LogDrinkIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a drink"
    static let description = IntentDescription("Logs a drink in Beanline with its usual amount.")

    @Parameter(title: "Drink")
    var drink: DrinkEntity

    init() {}

    init(drink: DrinkEntity) {
        self.drink = drink
    }

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$drink)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let outcome = try await IntentLogging.log(drinkID: drink.id)
        let status = outcome.status
        let level = Int(status.level.rounded())
        let dialog: IntentDialog = if let start = status.sleepZoneStart, !status.isInSleepZone {
            "\(outcome.drinkName) logged. \(level) mg in you, sleep zone from \(Copy.time(start))."
        } else {
            "\(outcome.drinkName) logged. \(level) mg in you."
        }
        return .result(value: status.todayTotal, dialog: dialog)
    }
}

/// Answers "How much caffeine do I have?" without opening the app.
struct CaffeineStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "Caffeine right now"
    static let description = IntentDescription("Tells you how much caffeine is in you and when your sleep zone begins.")

    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let context = ModelContext(try BeanlineStore.shared.get())
        let status = try BeanlineData.status(now: .now, settings: .current(), in: context)
        let level = Int(status.level.rounded())
        let dialog: IntentDialog = if status.isInSleepZone {
            "\(level) mg in you. You’re in the sleep zone."
        } else if let start = status.sleepZoneStart {
            "\(level) mg in you. Sleep zone from \(Copy.time(start))."
        } else {
            "\(level) mg in you."
        }
        return .result(value: level, dialog: dialog)
    }
}
