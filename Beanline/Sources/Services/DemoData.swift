#if DEBUG
import BeanlineKit
import Foundation
import SwiftData

/// Debug-only helpers for screenshots and reviews. Launch arguments:
/// - `-demoTime HH:mm`: shift the app's clock so "now" is that time today.
/// - `-demoData`: replace all data with the design canvas's week.
/// - `-skipOnboarding`: mark onboarding as done.
/// - `-resetOnboarding`: show onboarding again.
enum DemoData {
    static func applyLaunchArguments() {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-demoTime"), arguments.indices.contains(index + 1) {
            let parts = arguments[index + 1].split(separator: ":").compactMap { Int($0) }
            if parts.count == 2, let target = Calendar.current.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: .now) {
                AppClock.offset = target.timeIntervalSinceNow
            }
        }
        if arguments.contains("-skipOnboarding") {
            AppGroup.userDefaults.set(true, forKey: SettingsKey.hasCompletedOnboarding)
        }
        if arguments.contains("-resetOnboarding") {
            AppGroup.userDefaults.set(false, forKey: SettingsKey.hasCompletedOnboarding)
        }
    }

    @MainActor
    static func seedIfRequested(in context: ModelContext) {
        guard ProcessInfo.processInfo.arguments.contains("-demoData") else { return }
        let calendar = Calendar.current
        let now = AppClock.now
        let today = calendar.startOfDay(for: now)
        func at(_ dayOffset: Int, _ hour: Double) -> Date {
            (calendar.date(byAdding: .day, value: dayOffset, to: today) ?? today).addingTimeInterval(hour * 3600)
        }
        try? context.delete(model: ConsumptionEntry.self)
        try? context.delete(model: SleepRating.self)
        try? context.delete(model: ZeroCaffeineDay.self)

        // The canvas week (Verlauf) and a busier week before it.
        typealias Drink = (hour: Double, mg: Int, name: String, symbol: String)
        let filter: (Double, Int) -> Drink = { ($0, $1, "Filterkaffee", "mug") }
        let espresso: (Double) -> Drink = { ($0, 80, "Espresso", "cup.and.saucer") }
        let flatWhite: (Double, Int) -> Drink = { ($0, $1, "Flat White", "cup.and.saucer") }
        var week: [Int: [Drink]] = [
            0: [filter(7.5, 120), (10.25, 80, "Cappuccino", "cup.and.saucer"), espresso(13)],
            -1: [filter(7.5, 120), flatWhite(10, 90), espresso(16)],
            -3: [filter(8, 100), espresso(11.5)],
            -4: [filter(9.5, 120), filter(13, 120)],
            -5: [flatWhite(9, 130), filter(12, 120), flatWhite(15.5, 130), (18, 80, "Mate", "waterbottle")],
            -6: [filter(7.5, 120), espresso(11), espresso(16), (17.5, 30, "Cola", "wineglass")],
        ]
        for offset in 7...13 {
            week[-offset] = [filter(8, 130), espresso(11), espresso(15)]
        }

        for (offset, drinks) in week {
            for drink in drinks {
                let date = at(offset, drink.hour)
                guard date <= now else { continue }
                context.insert(ConsumptionEntry(drinkName: drink.name, caffeineMg: drink.mg, iconName: drink.symbol, timestamp: date, dailyLimitAtConsumptionMg: 400))
            }
        }
        context.insert(ZeroCaffeineDay(dateStamp: at(-2, 12)))
        let nights: [(Int, SleepQuality, Int)] = [(-2, .bad, 362), (-3, .good, 452), (-4, .good, 470), (-5, .good, 441), (-6, .bad, 380), (-7, .medium, 405)]
        for (offset, quality, minutes) in nights {
            let stamp = calendar.startOfDay(for: at(offset, 12))
            context.insert(SleepRating(dateStamp: stamp, quality: quality, durationMinutes: minutes, source: .both))
        }
        // Last night: duration from "Health", the felt quality still open (morning question).
        context.insert(SleepRating(dateStamp: calendar.startOfDay(for: at(-1, 12)), durationMinutes: 432, source: .health))
        try? context.save()
        Log.general.info("Seeded demo data.")
    }
}
#endif
