@testable import BeanlineKit
import Foundation
import Testing

private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}()

/// Times on consecutive December days.
private func times(_ clocks: [(Int, Int)]) -> [Date] {
    clocks.enumerated().map { index, clock in
        berlin.date(from: DateComponents(year: 2026, month: 12, day: 1 + index, hour: clock.0, minute: clock.1))!
    }
}

private func clock(_ minutes: Int) -> String {
    String(format: "%02d:%02d", minutes / 60, minutes % 60)
}

@Suite("Learned reminder times")
struct ReminderTimesTests {
    @Test func fallsBackWithoutHistory() {
        let learned = ReminderTimes.learn(firstDrinks: [], wakeTimes: [], calendar: berlin)
        #expect(learned == .fallback)
        #expect(clock(learned.tracking) == "11:00")
        #expect(clock(learned.sleepCheck) == "08:30")
        // Four days are not enough.
        let few = ReminderTimes.learn(firstDrinks: times([(7, 30), (7, 30), (7, 30), (7, 30)]), wakeTimes: [], calendar: berlin)
        #expect(few == .fallback)
    }

    @Test func trackingComesAfterTheUsualFirstDrink() {
        // Median 07:40 → + 90 min = 09:10 → quarter hour 09:15.
        let learned = ReminderTimes.learn(firstDrinks: times([(7, 30), (7, 40), (8, 50), (7, 35), (7, 45)]), wakeTimes: [], calendar: berlin)
        #expect(clock(learned.tracking) == "09:15")
        #expect(learned.trackingSource == .firstDrink)
        // Without Health the sleep check comes with the first coffee.
        #expect(clock(learned.sleepCheck) == "07:45")
        #expect(learned.sleepCheckSource == .firstDrink)
    }

    @Test func sleepCheckFollowsHealthWakeTimes() {
        let learned = ReminderTimes.learn(
            firstDrinks: times([(9, 0), (9, 10), (9, 5), (8, 55), (9, 0)]),
            wakeTimes: times([(6, 40), (6, 55), (7, 5), (6, 50), (6, 45), (8, 30)]),
            calendar: berlin
        )
        // Median wake 06:52 (even count: (6:50 + 6:55) / 2) → + 30 = 07:22 → 07:30.
        #expect(clock(learned.sleepCheck) == "07:30")
        #expect(learned.sleepCheckSource == .wakeTime)
        #expect(clock(learned.tracking) == "10:30")
    }

    @Test func timesStayWithinSensibleBounds() {
        let early = ReminderTimes.learn(firstDrinks: times(Array(repeating: (4, 30), count: 6)), wakeTimes: times(Array(repeating: (4, 0), count: 6)), calendar: berlin)
        #expect(clock(early.tracking) == "08:00")
        #expect(clock(early.sleepCheck) == "06:00")
        let late = ReminderTimes.learn(firstDrinks: times(Array(repeating: (13, 30), count: 6)), wakeTimes: times(Array(repeating: (11, 30), count: 6)), calendar: berlin)
        #expect(clock(late.tracking) == "14:00")
        #expect(clock(late.sleepCheck) == "11:00")
    }

    @Test func sleepCheckNeverComesAfterTracking() {
        // Wakes 09:45 but drinks the first coffee at 07:00 (night shift): sleep check is moved
        // an hour before the tracking reminder.
        let learned = ReminderTimes.learn(firstDrinks: times(Array(repeating: (7, 0), count: 5)), wakeTimes: times(Array(repeating: (9, 45), count: 5)), calendar: berlin)
        #expect(clock(learned.tracking) == "08:30")
        #expect(clock(learned.sleepCheck) == "07:30")
    }

    @Test func plannerUsesTheLearnedTimes() {
        let now = berlin.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 6))!
        let learned = ReminderTimes(sleepCheck: 7 * 60 + 15, tracking: 9 * 60 + 15, sleepCheckSource: .wakeTime, trackingSource: .firstDrink)
        let plan = ReminderPlanner.plan(
            .init(now: now, sleepCheckEnabled: true, lastCoffeeEnabled: false, trackingEnabled: true, deadline: nil, loggedToday: false, lastNightRated: false, times: learned),
            calendar: berlin
        )
        let first = plan.prefix(2).map { berlin.dateComponents([.hour, .minute], from: $0.date) }
        #expect(plan.first?.kind == .sleepCheck)
        #expect(first.map { "\($0.hour!):\($0.minute!)" } == ["7:15", "9:15"])
        // Switched off: nothing of that kind, whatever was learned.
        let off = ReminderPlanner.plan(
            .init(now: now, sleepCheckEnabled: false, lastCoffeeEnabled: false, trackingEnabled: true, deadline: nil, loggedToday: false, lastNightRated: false, times: learned),
            calendar: berlin
        )
        #expect(!off.contains { $0.kind == .sleepCheck })
    }
}
