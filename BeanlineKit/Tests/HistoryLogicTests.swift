@testable import BeanlineKit
import CaffeineModel
import Foundation
import Testing

private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    calendar.locale = Locale(identifier: "de_DE")
    calendar.firstWeekday = 2
    return calendar
}()

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
    berlin.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}

private func logged(_ d: Date, _ mg: Int, limit: Int = 400) -> DayRecords.Logged {
    DayRecords.Logged(intake: Intake(date: d, milligrams: mg), dailyLimit: limit)
}

@Suite("Day records")
struct DayRecordTests {
    @Test func buildGroupsByDayAndKeepsTheLimitOfTheDay() {
        let records = DayRecords.build(
            logged: [logged(date(2026, 12, 1, 8), 120, limit: 300), logged(date(2026, 12, 1, 16), 80, limit: 400), logged(date(2026, 12, 2, 9), 90)],
            caffeineFreeDays: [date(2026, 12, 3, 12)],
            nights: [date(2026, 12, 1): NightRecord(quality: .bad, durationMinutes: 350)],
            defaultLimit: 250,
            calendar: berlin
        )
        #expect(records.count == 3)
        let first = records[date(2026, 12, 1)]
        #expect(first?.total == 200)
        #expect(first?.dailyLimit == 400)
        #expect(first?.night?.isPoor == true)
        #expect(records[date(2026, 12, 3)]?.isCaffeineFree == true)
        #expect(records[date(2026, 12, 3)]?.dailyLimit == 250)
    }

    @Test func decafStillCountsAsCaffeineFree() {
        let decaf = DayRecord(day: date(2026, 12, 4), intakes: [Intake(date: date(2026, 12, 4, 9), milligrams: 5)], dailyLimit: 400)
        #expect(decaf.isCaffeineFree)
        #expect(decaf.lastCaffeine == nil)
        let coffee = DayRecord(day: date(2026, 12, 4), intakes: [Intake(date: date(2026, 12, 4, 9), milligrams: 80)], dailyLimit: 400)
        #expect(!coffee.isCaffeineFree)
    }

    @Test func untrackedDaysAreNotCaffeineFree() {
        let nightOnly = DayRecord(day: date(2026, 12, 5), intakes: [], dailyLimit: 400, night: NightRecord(quality: .good))
        #expect(!nightOnly.isTracked)
        #expect(!nightOnly.isCaffeineFree)
    }

    @Test func lateCutoffFollowsBedtime() {
        let day = date(2026, 12, 10)
        #expect(DayRecords.lateCutoff(on: day, bedtime: Bedtime(hour: 23, minute: 0), calendar: berlin) == date(2026, 12, 10, 15))
        #expect(DayRecords.lateCutoff(on: day, bedtime: Bedtime(hour: 22, minute: 30), calendar: berlin) == date(2026, 12, 10, 14))
        // After midnight the bedtime belongs to the evening before.
        #expect(DayRecords.lateCutoff(on: day, bedtime: Bedtime(hour: 0, minute: 30), calendar: berlin) == date(2026, 12, 10, 16))
    }

    @Test func levelAtBedtimePrefersHealthSleepOnset() {
        let curve = CaffeineCurve(halfLifeHours: 5)
        let intakes = [Intake(date: date(2026, 12, 10, 16), milligrams: 100)]
        var record = DayRecord(day: date(2026, 12, 10), intakes: intakes, dailyLimit: 400)
        let atSetting = DayRecords.levelAtBedtime(of: record, previous: nil, bedtime: Bedtime(hour: 21, minute: 0), curve: curve, calendar: berlin)
        #expect(abs(atSetting - 100 * pow(0.5, 1)) < 0.5)
        record.night = NightRecord(bedtime: date(2026, 12, 11, 2, 0))
        let atOnset = DayRecords.levelAtBedtime(of: record, previous: nil, bedtime: Bedtime(hour: 21, minute: 0), curve: curve, calendar: berlin)
        #expect(abs(atOnset - 100 * pow(0.5, 2)) < 0.5)
    }
}

@Suite("History filters")
struct HistoryFilterTests {
    let bedtime = Bedtime(hour: 23, minute: 0)

    @Test func filtersMatchTheirDays() {
        let late = DayRecord(day: date(2026, 12, 7), intakes: [Intake(date: date(2026, 12, 7, 15, 30), milligrams: 80)], dailyLimit: 400)
        let early = DayRecord(day: date(2026, 12, 8), intakes: [Intake(date: date(2026, 12, 8, 14, 59), milligrams: 80)], dailyLimit: 400)
        let lateDecaf = DayRecord(day: date(2026, 12, 9), intakes: [Intake(date: date(2026, 12, 9, 20), milligrams: 3)], dailyLimit: 400)
        let over = DayRecord(day: date(2026, 12, 10), intakes: [Intake(date: date(2026, 12, 10, 9), milligrams: 450)], dailyLimit: 400)
        let noLimit = DayRecord(day: date(2026, 12, 10), intakes: [Intake(date: date(2026, 12, 10, 9), milligrams: 450)], dailyLimit: 0)

        #expect(HistoryFilter.late.matches(late, bedtime: bedtime, calendar: berlin))
        #expect(!HistoryFilter.late.matches(early, bedtime: bedtime, calendar: berlin))
        #expect(!HistoryFilter.late.matches(lateDecaf, bedtime: bedtime, calendar: berlin))
        #expect(HistoryFilter.caffeineFree.matches(lateDecaf, bedtime: bedtime, calendar: berlin))
        #expect(HistoryFilter.overLimit.matches(over, bedtime: bedtime, calendar: berlin))
        #expect(!HistoryFilter.overLimit.matches(noLimit, bedtime: bedtime, calendar: berlin))
        #expect(!HistoryFilter.poorSleep.matches(nil, bedtime: bedtime, calendar: berlin))
    }

    @Test func poorSleepUsesTheFeltQualityFirst() {
        #expect(NightRecord(quality: .bad, durationMinutes: 480).isPoor)
        #expect(!NightRecord(quality: .good, durationMinutes: 300).isPoor)
        #expect(NightRecord(durationMinutes: 340).isPoor)
        #expect(!NightRecord(durationMinutes: 420).isPoor)
        #expect(!NightRecord().isPoor)
    }
}

@Suite("Month calendar")
struct MonthCalendarTests {
    @Test func decemberStartsOnTuesdayInAMondayWeek() {
        let weeks = MonthCalendar.weeks(ofMonthContaining: date(2026, 12, 19), calendar: berlin)
        #expect(weeks.count == 5)
        #expect(weeks.allSatisfy { $0.count == 7 })
        #expect(weeks[0][0] == nil)
        #expect(weeks[0][1] == date(2026, 12, 1))
        #expect(weeks[4][3] == date(2026, 12, 31))
        #expect(weeks[4][4] == nil)
        #expect(weeks.flatMap { $0 }.compactMap { $0 }.count == 31)
    }

    @Test func sundayFirstCalendarsShiftTheGrid() {
        var us = berlin
        us.firstWeekday = 1
        // 1 Feb 2026 is a Sunday: no leading gap, four full weeks.
        let weeks = MonthCalendar.weeks(ofMonthContaining: date(2026, 2, 10), calendar: us)
        #expect(weeks.count == 4)
        #expect(weeks[0][0] == date(2026, 2, 1))
    }

    @Test func monthsRunFromTheFirstEntryToToday() {
        let months = MonthCalendar.months(from: date(2026, 10, 30), through: date(2026, 12, 19), calendar: berlin)
        #expect(months == [date(2026, 10, 1), date(2026, 11, 1), date(2026, 12, 1)])
        #expect(MonthCalendar.months(from: date(2026, 12, 19), through: date(2026, 12, 19), calendar: berlin) == [date(2026, 12, 1)])
    }

    @Test func summaryCountsTrackedDaysUpToToday() {
        let records = DayRecords.build(
            logged: [
                logged(date(2026, 12, 1, 9), 200),
                logged(date(2026, 12, 2, 9), 450),
                logged(date(2026, 11, 30, 9), 999), // previous month
            ],
            caffeineFreeDays: [date(2026, 12, 3)],
            nights: [date(2026, 12, 1): NightRecord(quality: .bad), date(2026, 12, 2): NightRecord(durationMinutes: 480)],
            defaultLimit: 400,
            calendar: berlin
        )
        let summary = MonthCalendar.summary(of: records, monthContaining: date(2026, 12, 15), today: date(2026, 12, 3, 18), calendar: berlin)
        #expect(summary.trackedDays == 3)
        #expect(summary.averageMg == 217) // (200 + 450 + 0) / 3
        #expect(summary.caffeineFreeDays == 1)
        #expect(summary.overLimitDays == 1)
        #expect(summary.nights == 2)
        #expect(summary.poorNights == 1)

        let empty = MonthCalendar.summary(of: records, monthContaining: date(2026, 10, 15), today: date(2026, 12, 3), calendar: berlin)
        #expect(empty.trackedDays == 0)
        #expect(empty.averageMg == 0)
    }
}

@Suite("Milestones")
struct MilestoneTests {
    /// `count` consecutive days ending on 19 Dec, each with `mg` (0 = marked caffeine-free).
    private func days(_ count: Int, endingOn end: Date = date(2026, 12, 19), mg: (Int) -> Int, night: Bool = false) -> [Date: DayRecord] {
        var entries: [DayRecords.Logged] = []
        var free: Set<Date> = []
        var nights: [Date: NightRecord] = [:]
        for index in 0..<count {
            let day = berlin.date(byAdding: .day, value: -(count - 1 - index), to: end)!
            let amount = mg(index)
            if amount == 0 { free.insert(day) } else { entries.append(logged(day.addingTimeInterval(9 * 3600), amount)) }
            if night { nights[day] = NightRecord(quality: .good) }
        }
        return DayRecords.build(logged: entries, caffeineFreeDays: free, nights: nights, defaultLimit: 400, calendar: berlin)
    }

    @Test func trackedDayMilestonesAreReachedOnTheirDay() {
        let records = days(31, mg: { _ in 100 })
        let reached = Milestone.reached(in: records, calendar: berlin)
        #expect(reached.map(\.milestone) == [.trackedDays(7), .trackedDays(30)])
        #expect(reached[0].day == date(2026, 11, 25))
        #expect(reached[1].day == date(2026, 12, 18))
        let next = Milestone.next(in: records)
        #expect(next?.milestone == .trackedDays(100))
        #expect(next?.remaining == 69)
    }

    @Test func gapsDoNotResetTrackedDays() {
        var records = days(4, endingOn: date(2026, 12, 5), mg: { _ in 100 })
        records.merge(days(4, endingOn: date(2026, 12, 19), mg: { _ in 100 })) { $1 }
        #expect(Milestone.reached(in: records, calendar: berlin).map(\.milestone) == [.trackedDays(7)])
        #expect(Milestone.longestStreak(in: records, calendar: berlin) == 4)
    }

    @Test func caffeineFreeMilestones() {
        // Days 3…9 caffeine-free (seven in a row), the rest with coffee.
        let records = days(12, mg: { (3...9).contains($0) ? 0 : 100 })
        let reached = Milestone.reached(in: records, calendar: berlin)
        let first = reached.first { $0.milestone == .firstCaffeineFreeDay }
        let week = reached.first { $0.milestone == .caffeineFreeWeek }
        #expect(first?.day == date(2026, 12, 11))
        #expect(week?.day == date(2026, 12, 17))
    }

    @Test func sixCaffeineFreeDaysAreNoWeek() {
        let records = days(12, mg: { (3...8).contains($0) ? 0 : 100 })
        #expect(!Milestone.reached(in: records, calendar: berlin).contains { $0.milestone == .caffeineFreeWeek })
    }

    @Test func twoWeeksOfSleep() {
        let thirteen = days(13, mg: { _ in 100 }, night: true)
        #expect(!Milestone.reached(in: thirteen, calendar: berlin).contains { $0.milestone == .twoWeeksOfSleep })
        let fourteen = days(14, mg: { _ in 100 }, night: true)
        #expect(Milestone.reached(in: fourteen, calendar: berlin).contains { $0.milestone == .twoWeeksOfSleep && $0.day == date(2026, 12, 19) })
    }

    @Test func nothingTrackedNoMilestones() {
        #expect(Milestone.reached(in: [:], calendar: berlin).isEmpty)
        #expect(Milestone.next(in: [:])?.remaining == 7)
        #expect(Milestone.longestStreak(in: [:], calendar: berlin) == 0)
    }
}

@Suite("Drink by name")
struct DrinkByNameTests {
    private let custom = DrinkChoice(id: "custom", name: "Büro-Kaffee", symbolName: "mug", category: .coffee, sizes: [DrinkSize(milligrams: 110)])

    @Test func favouritesWinThenTheLibrary() {
        #expect(DrinkChoice.matching(name: "büro-kaffee", favorites: [custom])?.id == "custom")
        #expect(DrinkChoice.matching(name: "BURO-KAFFEE", favorites: [custom])?.id == "custom")
        let espresso = DrinkChoice.matching(name: "Espresso", favorites: [custom])
        #expect(espresso?.libraryID == "espresso")
        #expect(DrinkChoice.matching(name: "Gibt es nicht", favorites: [custom]) == nil)
        // Partial matches do not count.
        #expect(DrinkChoice.matching(name: "Büro", favorites: [custom]) == nil)
    }
}
