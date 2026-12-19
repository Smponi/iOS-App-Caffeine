@testable import BeanlineKit
import CaffeineModel
import Foundation
import Testing

private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    calendar.locale = Locale(identifier: "de_DE")
    return calendar
}()

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
    berlin.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}

private func clock(_ date: Date) -> String {
    let c = berlin.dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", c.hour!, c.minute!)
}

/// The canvas reference day: 07:30 120 mg, 10:15 80 mg, 13:00 80 mg; half-life 4 h.
private let canvasDay = [
    Intake(date: date(2026, 12, 18, 7, 30), milligrams: 120),
    Intake(date: date(2026, 12, 18, 10, 15), milligrams: 80),
    Intake(date: date(2026, 12, 18, 13, 0), milligrams: 80),
]
private let canvasSettings = SettingsSnapshot(dailyLimitMg: 400, halfLifeHours: 4, bedtime: Bedtime(hour: 23, minute: 30))

@Suite("NowStatus")
struct NowStatusTests {
    @Test func afternoonMatchesTheCanvas() {
        let status = NowStatus.compute(intakes: canvasDay, now: date(2026, 12, 18, 15, 20), settings: canvasSettings, lastNightAnswered: true, calendar: berlin)
        #expect(Int(status.level.rounded()) == 117)
        #expect(status.todayTotal == 280)
        #expect(status.remainingToLimit == 120)
        #expect(status.phase == .day)
        guard case .sleepZoneAndDeadline(let start, let deadline) = status.headline else {
            Issue.record("unexpected headline \(status.headline)")
            return
        }
        #expect(clock(start) == "20:20")
        #expect(clock(deadline) == "15:50")
        #expect(!status.showsPending)
    }

    @Test func pendingIsShownRightAfterADrink() {
        let now = date(2026, 12, 18, 15, 20)
        let intakes = canvasDay + [Intake(date: now.addingTimeInterval(-60), milligrams: 80)]
        let status = NowStatus.compute(intakes: intakes, now: now, settings: canvasSettings, lastNightAnswered: true, calendar: berlin)
        #expect(status.showsPending)
        #expect(Int(status.pending.rounded()) == 78)
    }

    @Test func morningAsksUntilAnswered() {
        let now = date(2026, 12, 18, 7, 40)
        let asked = NowStatus.compute(intakes: [], now: now, settings: canvasSettings, lastNightAnswered: false, calendar: berlin)
        #expect(asked.headline == .morningQuestion)
        let answered = NowStatus.compute(intakes: [], now: now, settings: canvasSettings, lastNightAnswered: true, calendar: berlin)
        guard case .deadlineOnly = answered.headline else {
            Issue.record("expected a deadline sentence, got \(answered.headline)")
            return
        }
        #expect(answered.isInSleepZone)
    }

    @Test func eveningSentences() {
        let intakes = canvasDay + [Intake(date: date(2026, 12, 18, 15, 30), milligrams: 80)]
        let late = NowStatus.compute(intakes: intakes, now: date(2026, 12, 18, 22, 10), settings: canvasSettings, lastNightAnswered: true, calendar: berlin)
        guard case .sleepZoneBeforeBedtime(let start) = late.headline else {
            Issue.record("unexpected headline \(late.headline)")
            return
        }
        #expect(start <= late.bedtime)
        let calm = NowStatus.compute(intakes: canvasDay, now: date(2026, 12, 18, 22, 10), settings: canvasSettings, lastNightAnswered: true, calendar: berlin)
        #expect(calm.headline == .inSleepZone)
    }

    @Test func overLimitWins() {
        let intakes = (0..<5).map { Intake(date: date(2026, 12, 18, 8 + $0, 0), milligrams: 100) }
        let status = NowStatus.compute(intakes: intakes, now: date(2026, 12, 18, 14, 0), settings: canvasSettings, lastNightAnswered: false, calendar: berlin)
        #expect(status.headline == .overLimit(total: 500, limit: 400))
        #expect(status.remainingToLimit == -100)
    }

    @Test func noLimitMeansNoOverLimit() {
        var settings = canvasSettings
        settings.dailyLimitMg = 0
        let intakes = (0..<5).map { Intake(date: date(2026, 12, 18, 8 + $0, 0), milligrams: 100) }
        let status = NowStatus.compute(intakes: intakes, now: date(2026, 12, 18, 14, 0), settings: settings, lastNightAnswered: true, calendar: berlin)
        #expect(status.remainingToLimit == nil)
        if case .overLimit = status.headline { Issue.record("no limit set") }
    }

    @Test func lineWindowSpans05To01() {
        let window = LineWindow.interval(containing: date(2026, 12, 18, 15, 20), calendar: berlin)
        #expect(window.start == date(2026, 12, 18, 5, 0))
        #expect(window.end == date(2026, 12, 19, 1, 0))
        let afterMidnight = LineWindow.interval(containing: date(2026, 12, 19, 0, 30), calendar: berlin)
        #expect(afterMidnight.start == date(2026, 12, 18, 5, 0))
    }
}

@Suite("Drink suggestions")
struct DrinkSuggestionTests {
    private var favorites: [DrinkChoice] {
        DrinkLibrary.defaultFavoriteIDs.compactMap(DrinkLibrary.drink(id:)).map(DrinkChoice.init)
    }

    private func ids(_ row: DrinkSuggestions.Row) -> [String] { row.choices.compactMap(\.libraryID) }

    @Test func morningPutsTheMugFirst() {
        let row = DrinkSuggestions.row(favorites: favorites, phase: .morning)
        #expect(ids(row) == ["filter-coffee", "espresso", "flat-white", "black-tea"])
        #expect(!row.caffeineFreeOnly)
    }

    @Test func afternoonPutsSmallDrinksFirst() {
        let row = DrinkSuggestions.row(favorites: favorites, phase: .day)
        #expect(ids(row) == ["espresso", "flat-white", "black-tea", "mate"])
    }

    @Test func eveningOffersOnlyCaffeineFree() {
        let row = DrinkSuggestions.row(favorites: favorites, phase: .evening)
        #expect(row.caffeineFreeOnly)
        #expect(ids(row) == ["decaf", "herbal-tea", "cocoa"])
        #expect(row.choices.allSatisfy { $0.isLowCaffeine })
    }

    @Test func eveningPrefersCaffeineFreeFavorites() {
        let rooibos = DrinkChoice(DrinkLibrary.drink(id: "rooibos")!)
        let row = DrinkSuggestions.row(favorites: favorites + [rooibos], phase: .night)
        #expect(ids(row) == ["rooibos", "decaf", "herbal-tea"])
    }

    @Test func summaryMentionsOtherSizes() {
        let espresso = DrinkChoice(DrinkLibrary.drink(id: "espresso")!)
        #expect(espresso.summary(locale: Locale(identifier: "de_DE")) == "80 mg · Single, Doppio 130 mg")
        let flatWhite = DrinkChoice(DrinkLibrary.drink(id: "flat-white")!)
        #expect(flatWhite.summary(locale: Locale(identifier: "de_DE")) == "130 mg · 0,2 l")
    }
}

@Suite("CSV export")
struct CSVExportTests {
    @Test func writesHeaderAndRowsOldestFirst() {
        let rows = [
            ExportRow(date: date(2026, 12, 18, 13, 0), drink: "Espresso", milligrams: 80, size: "Single", dailyLimitMg: 400),
            ExportRow(date: date(2026, 12, 18, 7, 30), drink: "Filterkaffee", milligrams: 120, size: nil, dailyLimitMg: 400),
        ]
        let csv = CSVExporter.csv(rows, timeZone: berlin.timeZone)
        #expect(csv == "date,time,drink,caffeine_mg,size,daily_limit_mg\r\n2026-12-18,07:30,Filterkaffee,120,,400\r\n2026-12-18,13:00,Espresso,80,Single,400\r\n")
    }

    @Test func escapesCommasQuotesAndNewlines() {
        #expect(CSVExporter.escape("Zartbitter, 50 g") == "\"Zartbitter, 50 g\"")
        #expect(CSVExporter.escape("Der \"Gute\"") == "\"Der \"\"Gute\"\"\"")
        #expect(CSVExporter.escape("a\nb") == "\"a\nb\"")
        #expect(CSVExporter.escape("Cold Brew") == "Cold Brew")
    }
}

@Suite("Widget timeline")
struct WidgetTimelineTests {
    @Test func entriesEveryQuarterHourUntilTheSleepZone() {
        let now = date(2026, 12, 18, 15, 20)
        let zone = date(2026, 12, 18, 20, 20)
        let plan = WidgetTimelinePlanner.plan(now: now, sleepZoneStart: zone, nextDayStart: date(2026, 12, 19, 5, 0))
        #expect(plan.dates.first == now)
        #expect(clock(plan.dates[1]) == "15:30")
        #expect(plan.dates.last == zone)
        #expect(plan.dates.count == 1 + 20 + 1) // now, 15:30 … 20:15, 20:20
        #expect(zip(plan.dates, plan.dates.dropFirst()).allSatisfy { $0 < $1 })
        #expect(plan.reloadAfter > zone)
    }

    @Test func inTheSleepZoneOneEntryAndAnHourlyReload() {
        let now = date(2026, 12, 18, 22, 0)
        let plan = WidgetTimelinePlanner.plan(now: now, sleepZoneStart: now, nextDayStart: date(2026, 12, 19, 5, 0))
        #expect(plan.dates == [now])
        #expect(plan.reloadAfter == now.addingTimeInterval(3600))
    }

    @Test func isCappedWhenTheSleepZoneIsNotInSight() {
        let now = date(2026, 12, 18, 15, 20)
        let plan = WidgetTimelinePlanner.plan(now: now, sleepZoneStart: nil, nextDayStart: date(2026, 12, 19, 5, 0))
        #expect(plan.dates.count == WidgetTimelinePlanner.maxEntries)
        #expect(plan.reloadAfter <= date(2026, 12, 19, 5, 0))
    }
}

@Suite("Reminders")
struct ReminderPlannerTests {
    private func inputs(now: Date, deadline: Date? = nil, logged: Bool = false, rated: Bool = false, all: Bool = true) -> ReminderPlanner.Inputs {
        .init(now: now, sleepCheckEnabled: all, lastCoffeeEnabled: all, trackingEnabled: all, deadline: deadline, loggedToday: logged, lastNightRated: rated)
    }

    @Test func plansAWeekAhead() {
        let plan = ReminderPlanner.plan(inputs(now: date(2026, 12, 18, 6, 0)), calendar: berlin)
        #expect(plan.filter { $0.kind == .sleepCheck }.count == 7)
        #expect(plan.filter { $0.kind == .tracking }.count == 7)
        #expect(clock(plan[0].date) == "08:30")
    }

    @Test func skipsTodayWhenAlreadyDone() {
        let plan = ReminderPlanner.plan(inputs(now: date(2026, 12, 18, 6, 0), logged: true, rated: true), calendar: berlin)
        let today = berlin.startOfDay(for: date(2026, 12, 18))
        #expect(!plan.contains { berlin.startOfDay(for: $0.date) == today })
        #expect(plan.count == 12)
    }

    @Test func lastCoffeeFifteenMinutesBeforeTheDeadline() {
        let plan = ReminderPlanner.plan(inputs(now: date(2026, 12, 18, 14, 0), deadline: date(2026, 12, 18, 15, 50)), calendar: berlin)
        let reminder = plan.first { $0.kind == .lastCoffee }
        #expect(reminder.map { clock($0.date) } == "15:35")
        let tooLate = ReminderPlanner.plan(inputs(now: date(2026, 12, 18, 15, 40), deadline: date(2026, 12, 18, 15, 50)), calendar: berlin)
        #expect(!tooLate.contains { $0.kind == .lastCoffee })
    }

    @Test func switchedOffMeansNothingPlanned() {
        #expect(ReminderPlanner.plan(inputs(now: date(2026, 12, 18, 6, 0), deadline: date(2026, 12, 18, 15, 0), all: false), calendar: berlin).isEmpty)
    }

    @Test func identifiersAreUniquePerKindAndDay() {
        let plan = ReminderPlanner.plan(inputs(now: date(2026, 12, 18, 6, 0)), calendar: berlin)
        #expect(Set(plan.map(\.identifier)).count == plan.count)
        #expect(plan.allSatisfy { $0.identifier.hasPrefix(ReminderScheduler.identifierPrefix) })
    }
}

@Suite("Sleep nights")
struct SleepNightTests {
    @Test func overlappingSourcesCountOnce() {
        let intervals = [
            DateInterval(start: date(2026, 12, 17, 23, 10), end: date(2026, 12, 18, 3, 0)),
            DateInterval(start: date(2026, 12, 18, 2, 0), end: date(2026, 12, 18, 4, 0)),   // watch overlaps phone
            DateInterval(start: date(2026, 12, 18, 4, 30), end: date(2026, 12, 18, 6, 52)),
        ]
        let night = SleepNights.summarize(intervals)!
        #expect(night.durationMinutes == 290 + 142)
        #expect(night.bedtime == date(2026, 12, 17, 23, 10))
        #expect(night.wakeTime == date(2026, 12, 18, 6, 52))
        #expect(SleepNights.summarize([]) == nil)
    }

    @Test func windowRunsFromEveningToNextAfternoon() {
        let window = SleepNights.window(forNightStartingOn: date(2026, 12, 17), calendar: berlin)
        #expect(window.start == date(2026, 12, 17, 18, 0))
        #expect(window.end == date(2026, 12, 18, 14, 0))
    }

    @Test func suggestedBedtimeIsTheMedianAcrossMidnight() {
        let bedtimes = [date(2026, 12, 10, 23, 20), date(2026, 12, 11, 0, 10), date(2026, 12, 12, 23, 40)]
        #expect(SleepNights.suggestedBedtime(from: bedtimes, calendar: berlin) == Bedtime(hour: 23, minute: 45))
        #expect(SleepNights.suggestedBedtime(from: [], calendar: berlin) == nil)
    }
}

@Suite("Week summary")
struct WeekSummaryTests {
    private func totals(_ values: [Int: Double]) -> [Date: Double] {
        Dictionary(uniqueKeysWithValues: values.map { (berlin.startOfDay(for: date(2026, 12, $0.key)), $0.value) })
    }

    @Test func calmerThanLastWeek() {
        // This week (12.–18.): 7 × 205 mg; last week (5.–11.): 7 × 250 mg → 18 % less.
        let values = Dictionary(uniqueKeysWithValues: (12...18).map { ($0, 205.0) } + (5...11).map { ($0, 250.0) })
        #expect(WeekSummary.compute(totals: totals(values), caffeineFreeDays: [], today: date(2026, 12, 18, 15, 0), calendar: berlin) == .calmer(percent: 18))
    }

    @Test func caffeineFreeDaysCountAsTracked() {
        let values = Dictionary(uniqueKeysWithValues: (12...17).map { ($0, 240.0) } + (5...11).map { ($0, 240.0) })
        let free: Set<Date> = [berlin.startOfDay(for: date(2026, 12, 18))]
        #expect(WeekSummary.compute(totals: totals(values), caffeineFreeDays: free, today: date(2026, 12, 18, 15, 0), calendar: berlin) == .calmer(percent: 14))
    }

    @Test func firstWeekShowsTheAverage() {
        let values = [17: 200.0, 18: 300.0]
        #expect(WeekSummary.compute(totals: totals(values), caffeineFreeDays: [], today: date(2026, 12, 18, 15, 0), calendar: berlin) == .average(milligrams: 250))
        #expect(WeekSummary.compute(totals: [:], caffeineFreeDays: [], today: date(2026, 12, 18), calendar: berlin) == .empty)
    }

    @Test func smallChangesAreSimilar() {
        let values = Dictionary(uniqueKeysWithValues: (12...18).map { ($0, 204.0) } + (5...11).map { ($0, 200.0) })
        #expect(WeekSummary.compute(totals: totals(values), caffeineFreeDays: [], today: date(2026, 12, 18, 15, 0), calendar: berlin) == .similar)
    }
}

@Suite("Atmosphere")
struct AtmosphereTests {
    @Test func nightIsDarkEvenInLightMode() {
        #expect(Atmosphere(phase: .night, colorScheme: .light).palette.isDark)
        #expect(!Atmosphere(phase: .day, colorScheme: .light).palette.isDark)
        #expect(Atmosphere(phase: .day, colorScheme: .dark).palette.isDark)
    }

    @Test func textFlipsHalfWayIntoTheNight() {
        let early = Atmosphere(blend: .init(phase: .evening, next: .night, fraction: 0.4), colorScheme: .light)
        let late = Atmosphere(blend: .init(phase: .evening, next: .night, fraction: 0.6), colorScheme: .light)
        #expect(!early.palette.isDark)
        #expect(late.palette.isDark)
    }
}
