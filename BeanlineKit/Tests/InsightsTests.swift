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

private let today = berlin.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 15, minute: 20))!
private let settings = SettingsSnapshot(halfLifeHours: 5, sleepThresholdMg: 50, bedtime: Bedtime(hour: 23, minute: 0))

/// A day `offset` days before today with drinks at the given hours (80 mg each) and a night.
private func day(_ offset: Int, drinks: [Double], quality: SleepQuality? = nil, minutes: Int? = nil, tracked: Bool = true) -> DayRecord {
    let start = berlin.date(byAdding: .day, value: -offset, to: berlin.startOfDay(for: today))!
    let intakes = drinks.map { Intake(date: start.addingTimeInterval($0 * 3600), milligrams: 80) }
    let night = (quality != nil || minutes != nil) ? NightRecord(quality: quality, durationMinutes: minutes) : nil
    return DayRecord(day: start, intakes: tracked ? intakes : [], isMarkedCaffeineFree: false, dailyLimit: 400, night: night)
}

private func records(_ days: [DayRecord]) -> [Date: DayRecord] {
    Dictionary(days.map { ($0.day, $0) }) { first, _ in first }
}

@Suite("Insights")
struct InsightsTests {
    /// 20 nights: every other day an espresso at 16:00, followed by a tired night.
    private func lateCoffeeHurts(quality: Bool = true, duration: Bool = false) -> [Date: DayRecord] {
        records((1...20).map { offset in
            let late = offset % 2 == 0
            return day(
                offset,
                drinks: late ? [8, 11, 16] : [8, 11],
                quality: quality ? (late ? (offset % 4 == 0 ? .bad : .medium) : .good) : nil,
                minutes: duration ? (late ? 380 + offset : 450 + offset) : nil
            )
        })
    }

    @Test func needsTwoWeeksOfNights() {
        let thirteen = records((1...13).map { day($0, drinks: [8], quality: .good) })
        #expect(Insights.analyze(records: thirteen, today: today, settings: settings, calendar: berlin) == .notEnoughData(nights: 13))
        let fourteen = records((1...14).map { day($0, drinks: [8], quality: .good) })
        #expect(Insights.analyze(records: fourteen, today: today, settings: settings, calendar: berlin) == .noClearPattern(nights: 14))
    }

    @Test func untrackedDaysTodayAndOldNightsDoNotCount() {
        var days = (1...12).map { day($0, drinks: [8], quality: .good) }
        days.append(day(13, drinks: [], quality: .good, tracked: false)) // caffeine unknown
        days.append(day(0, drinks: [8], quality: .good))                 // today: night not over
        days.append(day(120, drinks: [8], quality: .good))               // beyond the lookback
        days.append(day(14, drinks: [8]))                                // no night
        #expect(Insights.analyze(records: records(days), today: today, settings: settings, calendar: berlin) == .notEnoughData(nights: 12))
    }

    @Test func lateCaffeineWithWorseNightsIsFound() {
        let result = Insights.analyze(records: lateCoffeeHurts(), today: today, settings: settings, calendar: berlin)
        guard case .insight(let insight) = result else {
            Issue.record("expected an insight, got \(result)")
            return
        }
        // Late caffeine and the level at bedtime split these days identically; the earlier
        // candidate (late caffeine) wins the tie, as in the concept's sentence.
        #expect(insight.factor == .lateCaffeine(hour: 15))
        #expect(insight.nights == 20)
        guard case .quality(let difference) = insight.outcome else {
            Issue.record("expected a quality outcome")
            return
        }
        #expect(abs(difference - 0.75) < 0.001) // rested 1.0 vs (0 + 0.5) / 2
        let sentence = Insights.sentence(for: result, calendar: berlin)
        #expect(sentence.contains("15"))
        #expect(Insights.footnote(for: result)?.contains("20") == true)
    }

    @Test func durationFromHealthAloneIsEnough() {
        let result = Insights.analyze(records: lateCoffeeHurts(quality: false, duration: true), today: today, settings: settings, calendar: berlin)
        guard case .insight(let insight) = result, case .duration(let minutes) = insight.outcome else {
            Issue.record("expected a duration insight, got \(result)")
            return
        }
        #expect(minutes == 69) // (450 + 10.5…) − (380 + 11.0…): odd vs even offsets
    }

    @Test func moreCaffeineWithBetterSleepIsNoInsight() {
        let reversed = records((1...20).map { offset in
            let late = offset % 2 == 0
            return day(offset, drinks: late ? [8, 16] : [8], quality: late ? .good : .bad)
        })
        #expect(Insights.analyze(records: reversed, today: today, settings: settings, calendar: berlin) == .noClearPattern(nights: 20))
    }

    @Test func tooFewLateDaysAreNotCompared() {
        // Only three late days: below the minimum group even though all three nights were bad.
        let days = records((1...20).map { offset in
            let late = offset <= 3
            return day(offset, drinks: late ? [8, 17] : [8], quality: late ? .bad : .good)
        })
        let result = Insights.analyze(records: days, today: today, settings: settings, calendar: berlin)
        if case .insight(let insight) = result {
            #expect(insight.factor != .lateCaffeine(hour: 15))
        }
    }

    @Test func noisyDifferencesStayQuiet() {
        // Same mix of nights on both sides.
        let qualities: [SleepQuality] = [.good, .medium, .bad, .good]
        let days = records((1...24).map { offset in
            day(offset, drinks: offset % 2 == 0 ? [8, 16] : [8], quality: qualities[(offset / 2) % 4])
        })
        #expect(Insights.analyze(records: days, today: today, settings: settings, calendar: berlin) == .noClearPattern(nights: 24))
    }

    @Test func dailyTotalUsesTheMedianInFiftyMilligramSteps() {
        // Low days 160 mg, high days 320 mg; the time of day is the same.
        let days = records((1...20).map { offset in
            let high = offset % 2 == 0
            return day(offset, drinks: high ? [7, 8, 9, 10] : [7, 8], quality: high ? .bad : .good)
        })
        let result = Insights.analyze(records: days, today: today, settings: settings, calendar: berlin)
        guard case .insight(let insight) = result else {
            Issue.record("expected an insight, got \(result)")
            return
        }
        #expect(insight.factor == .dailyTotal(milligrams: 250))
    }

    @Test func welchAndMedian() {
        let values: [(value: Double, high: Bool)] = [(1, false), (1, false), (0.5, false), (1, false), (0, true), (0.5, true), (0, true), (0, true)]
        let test = Insights.welch(values)
        #expect(abs((test?.difference ?? 0) - 0.75) < 0.001)
        #expect((test?.t ?? 0) > 4)
        #expect(Insights.welch(Array(values.prefix(6))) == nil) // two in the high group
        #expect(Insights.median([3, 1, 2]) == 2)
        #expect(Insights.median([4, 1, 2, 3]) == 2.5)
        #expect(Insights.median([]) == nil)
    }

    @Test func placeholderCopy() {
        #expect(Insights.footnote(for: .notEnoughData(nights: 3)) == nil)
        #expect(Insights.sentence(for: .notEnoughData(nights: 4), calendar: berlin).contains("10"))
        #expect(Insights.hourText(15, berlin) == "15 Uhr")
    }
}

@Suite("Insights – last coffee")
struct LastCoffeeInsightTests {
    @Test func usualLastCoffeeAfterNoonIsCompared() {
        // Last coffee alternates 13:00 / 14:30; the later days end in tired nights. Bedtime
        // 01:00 moves the late cutoff to 17:00, so only the last-coffee split separates them.
        let lateBed = SettingsSnapshot(halfLifeHours: 3, sleepThresholdMg: 50, bedtime: Bedtime(hour: 1, minute: 0))
        let days = Dictionary((1...20).map { offset -> (Date, DayRecord) in
            let later = offset % 2 == 0
            let record = day(offset, drinks: [8, later ? 14.5 : 13], quality: later ? .bad : .good)
            return (record.day, record)
        }) { first, _ in first }
        let result = Insights.analyze(records: days, today: today, settings: lateBed, calendar: berlin)
        guard case .insight(let insight) = result else {
            Issue.record("expected an insight, got \(result)")
            return
        }
        #expect(insight.factor == .lastDrink(hour: 14))
    }
}
