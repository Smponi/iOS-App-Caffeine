import CaffeineModel
import Foundation
import SwiftData
import WidgetKit

/// Data operations shared by the app, the widget extension and App Intents.
///
/// Every function works on a caller-provided `ModelContext`: the app passes its main context,
/// intents and widgets create one from ``BeanlineStore/shared``.
public enum BeanlineData {
    /// How far back intakes still matter for the curve (a 7 h half-life leaves ~1 % after 48 h).
    public static let curveLookback: TimeInterval = 36 * 3600

    // MARK: Reading

    public static func favorites(in context: ModelContext) throws -> [DrinkChoice] {
        let descriptor = FetchDescriptor<DrinkDefinition>(
            predicate: #Predicate { $0.isFavorite },
            sortBy: [SortDescriptor(\.favoriteOrder), SortDescriptor(\.createdAt)]
        )
        return try context.fetch(descriptor).map(DrinkChoice.init)
    }

    /// The drink behind a ``DrinkChoice/id``: a stored definition (UUID) or `library:<id>`.
    public static func drink(id: String, in context: ModelContext) throws -> DrinkChoice? {
        if let uuid = UUID(uuidString: id) {
            let descriptor = FetchDescriptor<DrinkDefinition>(predicate: #Predicate { $0.id == uuid })
            return try context.fetch(descriptor).first.map(DrinkChoice.init)
        }
        if id.hasPrefix("library:"), let drink = DrinkLibrary.drink(id: String(id.dropFirst("library:".count))) {
            return DrinkChoice(drink)
        }
        return nil
    }

    public static func entries(since start: Date, in context: ModelContext) throws -> [ConsumptionEntry] {
        let descriptor = FetchDescriptor<ConsumptionEntry>(
            predicate: #Predicate { $0.timestamp >= start },
            sortBy: [SortDescriptor(\.timestamp)]
        )
        return try context.fetch(descriptor)
    }

    public static func intakes(around now: Date, in context: ModelContext) throws -> [Intake] {
        try entries(since: now.addingTimeInterval(-curveLookback), in: context).map(\.intake)
    }

    /// The `SleepRating.dateStamp` of the night that ended on the morning of `now`'s logical day.
    public static func lastNightStamp(now: Date, calendar: Calendar = .current) -> Date {
        let dayStart = Bedtime.logicalDayStart(containing: now, calendar: calendar)
        let day = calendar.startOfDay(for: dayStart)
        return calendar.date(byAdding: .day, value: -1, to: day) ?? day.addingTimeInterval(-86_400)
    }

    public static func rating(forNight stamp: Date, in context: ModelContext) throws -> SleepRating? {
        try context.fetch(FetchDescriptor<SleepRating>(predicate: #Predicate { $0.dateStamp == stamp })).first
    }

    public static func lastNightRated(now: Date, in context: ModelContext, calendar: Calendar = .current) -> Bool {
        let stamp = lastNightStamp(now: now, calendar: calendar)
        return ((try? rating(forNight: stamp, in: context))??.quality) != nil
    }

    public static func status(now: Date, settings: SettingsSnapshot, in context: ModelContext, calendar: Calendar = .current) throws -> NowStatus {
        NowStatus.compute(
            intakes: try intakes(around: now, in: context),
            now: now,
            settings: settings,
            lastNightAnswered: lastNightRated(now: now, in: context, calendar: calendar),
            calendar: calendar
        )
    }

    /// Reminder times learned from the last four weeks: first caffeinated drinks and Health
    /// wake times (``ReminderTimes/learn(firstDrinks:wakeTimes:calendar:)``).
    public static func reminderTimes(now: Date, in context: ModelContext, calendar: Calendar = .current) -> ReminderTimes {
        let todayStart = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -ReminderTimes.lookbackDays, to: todayStart) ?? todayStart
        let entries = (try? self.entries(since: start, in: context)) ?? []
        // Past days only: today's first drink may still be ahead.
        let byDay = Dictionary(grouping: entries.filter { $0.timestamp < todayStart && Double($0.caffeineMg) > DayRecord.caffeineFreeBound }) {
            calendar.startOfDay(for: $0.timestamp)
        }
        let firstDrinks = byDay.values.compactMap { $0.map(\.timestamp).min() }
        let nights = (try? context.fetch(FetchDescriptor<SleepRating>(predicate: #Predicate { $0.dateStamp >= start }))) ?? []
        return ReminderTimes.learn(firstDrinks: firstDrinks, wakeTimes: nights.compactMap(\.wakeTime), calendar: calendar)
    }

    // MARK: Writing

    /// Logs a drink. The caller saves (the app's autosave or an explicit `save()`).
    @discardableResult
    public static func log(
        _ choice: DrinkChoice,
        size: DrinkSize? = nil,
        milligrams: Int? = nil,
        at date: Date = .now,
        dailyLimit: Int,
        in context: ModelContext
    ) -> ConsumptionEntry {
        let size = size ?? choice.defaultSize
        let entry = ConsumptionEntry(
            drinkName: choice.name,
            caffeineMg: max(0, milligrams ?? size.milligrams),
            iconName: choice.symbolName,
            timestamp: date,
            dailyLimitAtConsumptionMg: dailyLimit,
            sizeLabel: size.displayLabel(),
            sourceDrinkID: choice.definitionID
        )
        context.insert(entry)
        return entry
    }

    public static func rateNight(_ stamp: Date, quality: SleepQuality?, in context: ModelContext) throws {
        if let existing = try rating(forNight: stamp, in: context) {
            existing.quality = quality
            if existing.durationMinutes != nil, quality != nil { existing.source = .both }
        } else if let quality {
            context.insert(SleepRating(dateStamp: stamp, quality: quality, source: .manual))
        }
    }

    /// Stores what Health knows about a night, keeping a felt quality that was entered by hand.
    public static func applyHealthNight(_ summary: NightSummary, stamp: Date, in context: ModelContext) throws {
        if let existing = try rating(forNight: stamp, in: context) {
            existing.durationMinutes = summary.durationMinutes
            existing.bedtime = summary.bedtime
            existing.wakeTime = summary.wakeTime
            existing.source = existing.quality == nil ? .health : .both
        } else {
            context.insert(SleepRating(
                dateStamp: stamp,
                durationMinutes: summary.durationMinutes,
                bedtime: summary.bedtime,
                wakeTime: summary.wakeTime,
                source: .health
            ))
        }
    }

    public static func setCaffeineFree(_ day: Date, _ isCaffeineFree: Bool, in context: ModelContext, calendar: Calendar = .current) throws {
        let stamp = calendar.startOfDay(for: day)
        let existing = try context.fetch(FetchDescriptor<ZeroCaffeineDay>(predicate: #Predicate { $0.dateStamp == stamp }))
        if isCaffeineFree {
            if existing.isEmpty { context.insert(ZeroCaffeineDay(dateStamp: stamp, calendar: calendar)) }
        } else {
            existing.forEach(context.delete)
        }
    }

    /// Deletes every entry, drink, night and caffeine-free day, then re-seeds the default
    /// favourites so the app stays usable.
    public static func deleteEverything(in context: ModelContext) throws {
        try context.delete(model: ConsumptionEntry.self)
        try context.delete(model: DrinkDefinition.self)
        try context.delete(model: SleepRating.self)
        try context.delete(model: ZeroCaffeineDay.self)
        for (order, id) in DrinkLibrary.defaultFavoriteIDs.enumerated() {
            guard let drink = DrinkLibrary.drink(id: id) else { continue }
            context.insert(drink.makeDefinition(isFavorite: true, favoriteOrder: order))
        }
        try context.save()
    }

    public static func exportRows(in context: ModelContext) throws -> [ExportRow] {
        try context.fetch(FetchDescriptor<ConsumptionEntry>(sortBy: [SortDescriptor(\.timestamp)])).map {
            ExportRow(date: $0.timestamp, drink: $0.drinkName, milligrams: $0.caffeineMg, size: $0.sizeLabel, dailyLimitMg: $0.dailyLimitAtConsumptionMg)
        }
    }

    // MARK: Side effects

    /// Everything that must follow a data change outside the UI: widget timelines, controls
    /// (they show the first favourite) and the reminders that depend on the data.
    public static func didChange(container: ModelContainer) async {
        WidgetCenter.shared.reloadAllTimelines()
        ControlCenter.shared.reloadAllControls()
        await ReminderScheduler.refresh(container: container)
    }
}
