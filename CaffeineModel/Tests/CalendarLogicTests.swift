import CaffeineModel
import Foundation
import Testing

@Suite("DailyStats")
struct DailyStatsTests {
    @Test func noEntriesMeansZeroTotalAndNoStreak() {
        let today = date(2026, 12, 18, 12)
        #expect(DailyStats.total(of: [], onDayContaining: today, calendar: berlin) == 0)
        #expect(DailyStats.totalsByDay(of: [], calendar: berlin).isEmpty)
        #expect(DailyStats.streak(trackedDays: [], today: today, calendar: berlin) == 0)
    }

    @Test func totalCountsOnlyTheCalendarDay() {
        let intakes = [
            Intake(date: date(2026, 12, 17, 23, 59), milligrams: 80),
            Intake(date: date(2026, 12, 18, 0, 0), milligrams: 120),
            Intake(date: date(2026, 12, 18, 15, 0), milligrams: 80),
            Intake(date: date(2026, 12, 19, 0, 0), milligrams: 50),
        ]
        #expect(DailyStats.total(of: intakes, onDayContaining: date(2026, 12, 18, 9), calendar: berlin) == 200)
        let byDay = DailyStats.totalsByDay(of: intakes, calendar: berlin)
        #expect(byDay[date(2026, 12, 17)] == 80)
        #expect(byDay[date(2026, 12, 18)] == 200)
        #expect(byDay[date(2026, 12, 19)] == 50)
    }

    @Test func totalIncludesFutureEntriesOfTheSameDay() {
        // A drink logged for later today still belongs to today's total.
        let intakes = [Intake(date: date(2026, 12, 18, 20, 0), milligrams: 80)]
        #expect(DailyStats.total(of: intakes, onDayContaining: date(2026, 12, 18, 8), calendar: berlin) == 80)
    }

    @Test func dstDaysAreOneDayEach() {
        // 29.03.2026 has 23 hours, 25.10.2026 has 25 hours.
        let spring = DailyStats.dayInterval(containing: date(2026, 3, 29, 12), calendar: berlin)
        #expect(spring.upperBound.timeIntervalSince(spring.lowerBound) == 23 * 3600)
        let fall = DailyStats.dayInterval(containing: date(2026, 10, 25, 12), calendar: berlin)
        #expect(fall.upperBound.timeIntervalSince(fall.lowerBound) == 25 * 3600)

        let lateOnFallDay = [Intake(date: date(2026, 10, 25, 23, 30), milligrams: 80)]
        #expect(DailyStats.total(of: lateOnFallDay, onDayContaining: date(2026, 10, 25, 1), calendar: berlin) == 80)
    }

    @Test func streakCountsConsecutiveDays() {
        let days = [date(2026, 12, 18, 9), date(2026, 12, 17, 20), date(2026, 12, 16, 7), date(2026, 12, 14, 7)]
        #expect(DailyStats.streak(trackedDays: days, today: date(2026, 12, 18, 21), calendar: berlin) == 3)
    }

    @Test func untrackedTodayDoesNotBreakStreak() {
        let days = [date(2026, 12, 17, 9), date(2026, 12, 16, 9)]
        #expect(DailyStats.streak(trackedDays: days, today: date(2026, 12, 18, 8), calendar: berlin) == 2)
    }

    @Test func gapBeforeYesterdayEndsStreak() {
        let days = [date(2026, 12, 16, 9), date(2026, 12, 15, 9)]
        #expect(DailyStats.streak(trackedDays: days, today: date(2026, 12, 18, 8), calendar: berlin) == 0)
    }

    @Test func streakSpansDaylightSavingTransitions() {
        let days = (0..<5).map { date(2026, 3, 27 + $0, 12) } // 27.–31.03., across 29.03.
        #expect(DailyStats.streak(trackedDays: days, today: date(2026, 3, 31, 20), calendar: berlin) == 5)
        let fall = (0..<4).map { date(2026, 10, 24 + $0, 0, 30) } // 24.–27.10., across 25.10.
        #expect(DailyStats.streak(trackedDays: fall, today: date(2026, 10, 27, 23), calendar: berlin) == 4)
    }

    @Test func duplicateDaysCountOnce() {
        let days = [date(2026, 12, 18, 8), date(2026, 12, 18, 12), date(2026, 12, 18, 19)]
        #expect(DailyStats.streak(trackedDays: days, today: date(2026, 12, 18, 20), calendar: berlin) == 1)
    }
}

@Suite("Bedtime")
struct BedtimeTests {
    @Test func normalisesMinutes() {
        #expect(Bedtime(minutesAfterMidnight: 1440).minutesAfterMidnight == 0)
        #expect(Bedtime(minutesAfterMidnight: -30).minutesAfterMidnight == 1410)
        #expect(Bedtime(hour: 23, minute: 30).hour == 23)
    }

    @Test func logicalDayStartsAtFive() {
        #expect(Bedtime.logicalDayStart(containing: date(2026, 12, 18, 3), calendar: berlin) == date(2026, 12, 17, 5))
        #expect(Bedtime.logicalDayStart(containing: date(2026, 12, 18, 5), calendar: berlin) == date(2026, 12, 18, 5))
        #expect(Bedtime.logicalDayStart(containing: date(2026, 12, 18, 23), calendar: berlin) == date(2026, 12, 18, 5))
    }

    @Test func eveningBedtimeIsSameCalendarDay() {
        let bed = Bedtime(hour: 23, minute: 30).date(endingDayContaining: date(2026, 12, 18, 15), calendar: berlin)
        #expect(bed == date(2026, 12, 18, 23, 30))
    }

    @Test func bedtimeAfterMidnightBelongsToTheEveningBefore() {
        let bedtime = Bedtime(hour: 0, minute: 30)
        #expect(bedtime.date(endingDayContaining: date(2026, 12, 18, 15), calendar: berlin) == date(2026, 12, 19, 0, 30))
        // At 00:10 we are still in the logical day of the 18th.
        #expect(bedtime.date(endingDayContaining: date(2026, 12, 19, 0, 10), calendar: berlin) == date(2026, 12, 19, 0, 30))
    }

    @Test func pastBedtimeReturnsBedtimeInThePast() {
        let bed = Bedtime(hour: 23, minute: 0).date(endingDayContaining: date(2026, 12, 19, 1, 0), calendar: berlin)
        #expect(bed == date(2026, 12, 18, 23, 0))
    }

    @Test func bedtimeOnDaylightSavingDays() {
        let spring = Bedtime(hour: 23, minute: 0).date(endingDayContaining: date(2026, 3, 29, 10), calendar: berlin)
        #expect(spring == date(2026, 3, 29, 23, 0))
        let fall = Bedtime(hour: 23, minute: 0).date(endingDayContaining: date(2026, 10, 25, 10), calendar: berlin)
        #expect(fall == date(2026, 10, 25, 23, 0))
    }

    @Test func codableRoundTrip() throws {
        let bedtime = Bedtime(hour: 22, minute: 45)
        let decoded = try JSONDecoder().decode(Bedtime.self, from: JSONEncoder().encode(bedtime))
        #expect(decoded == bedtime)
    }
}

@Suite("DayPhase")
struct DayPhaseTests {
    let bedtime = Bedtime.default // 23:00

    @Test("Phases for the default bedtime", arguments: [
        (5, 0, DayPhase.morning), (10, 59, .morning), (11, 0, .day), (17, 59, .day),
        (18, 0, .evening), (21, 59, .evening), (22, 0, .night), (2, 0, .night), (4, 59, .night),
    ])
    func defaultPhases(hour: Int, minute: Int, expected: DayPhase) {
        #expect(DayPhase.at(date(2026, 12, 18, hour, minute), bedtime: bedtime, calendar: berlin) == expected)
    }

    @Test func earlyBedtimeBringsDuskEarlier() {
        let early = Bedtime(hour: 21, minute: 0)
        #expect(DayPhase.at(date(2026, 12, 18, 16, 30), bedtime: early, calendar: berlin) == .evening)
        #expect(DayPhase.at(date(2026, 12, 18, 20, 30), bedtime: early, calendar: berlin) == .night)
    }

    @Test func lateBedtimeKeepsEveningLonger() {
        let late = Bedtime(hour: 1, minute: 0)
        #expect(DayPhase.at(date(2026, 12, 18, 23, 30), bedtime: late, calendar: berlin) == .evening)
        #expect(DayPhase.at(date(2026, 12, 19, 0, 30), bedtime: late, calendar: berlin) == .night)
    }

    @Test func blendFadesDuringTheLastHour() {
        let early = DayPhase.blend(at: date(2026, 12, 18, 9, 0), bedtime: bedtime, calendar: berlin)
        #expect(early.phase == .morning && early.fraction == 0)
        let mid = DayPhase.blend(at: date(2026, 12, 18, 10, 30), bedtime: bedtime, calendar: berlin)
        #expect(mid.phase == .morning && mid.next == .day && mid.fraction.isClose(to: 0.5))
        let night = DayPhase.blend(at: date(2026, 12, 19, 4, 45), bedtime: bedtime, calendar: berlin)
        #expect(night.phase == .night && night.next == .morning && night.fraction.isClose(to: 0.75))
    }
}
