import CaffeineModel
import Foundation
import Testing

@Suite("SleepForecast")
struct SleepForecastTests {
    let forecast = SleepForecast(curve: CaffeineCurve())

    /// Canvas reference scene (half-life 4 h).
    let reference = SleepForecast(curve: CaffeineCurve(halfLifeHours: 4))
    let referenceIntakes = [
        Intake(date: date(2026, 12, 18, 7, 30), milligrams: 120),
        Intake(date: date(2026, 12, 18, 10, 15), milligrams: 80),
        Intake(date: date(2026, 12, 18, 13, 0), milligrams: 80),
    ]
    let referenceNow = date(2026, 12, 18, 15, 20)

    // MARK: Sleep zone

    @Test func noEntriesMeansAlreadyInSleepZone() {
        let now = date(2026, 12, 18, 9, 0)
        #expect(forecast.sleepZoneStart(intakes: [], now: now) == now)
        #expect(forecast.isInSleepZone(intakes: [], now: now))
    }

    @Test func freshDrinkIsNotYetSleepZone() {
        // Logged right now: level is still 0, but it will rise above 50 mg.
        let now = date(2026, 12, 18, 9, 0)
        let intakes = [Intake(date: now, milligrams: 80)]
        let start = try! #require(forecast.sleepZoneStart(intakes: intakes, now: now))
        // 80 · 0.5^(t/5h) = 50  →  t = 5 h · log2(1.6) ≈ 3 h 23.4 min
        #expect(clock(start) == "12:24")
        #expect(!forecast.isInSleepZone(intakes: intakes, now: now))
    }

    @Test func smallDrinkNeverReachesThreshold() {
        let now = date(2026, 12, 18, 20, 0)
        let intakes = [Intake(date: now.addingTimeInterval(-600), milligrams: 10)]
        #expect(forecast.sleepZoneStart(intakes: intakes, now: now) == now)
    }

    @Test func matchesDesignReferenceSleepZone() {
        let start = try! #require(reference.sleepZoneStart(intakes: referenceIntakes, now: referenceNow))
        // Exact crossing 20:15:38 → minute 20:16 → shown rounded up to 5 min: 20:20.
        #expect(clock(start) == "20:16")
        #expect(clock(start.roundedUp(toMultipleOf: 300)) == "20:20")
    }

    @Test func futureEntryDelaysSleepZone() {
        let now = date(2026, 12, 18, 14, 0)
        let planned = [Intake(date: date(2026, 12, 18, 17, 0), milligrams: 200)]
        let start = try! #require(forecast.sleepZoneStart(intakes: planned, now: now))
        #expect(start > date(2026, 12, 18, 17, 0))
    }

    @Test func absurdAmountHasNoSleepZoneWithinHorizon() {
        let now = date(2026, 12, 18, 8, 0)
        let short = SleepForecast(curve: CaffeineCurve(), horizon: 6 * 3600)
        let intakes = [Intake(date: now.addingTimeInterval(-3600), milligrams: 2000)]
        #expect(short.sleepZoneStart(intakes: intakes, now: now) == nil)
    }

    @Test func sleepZoneAcrossMidnight() {
        let now = date(2026, 12, 18, 22, 0)
        let intakes = [Intake(date: date(2026, 12, 18, 21, 30), milligrams: 160)]
        let start = try! #require(forecast.sleepZoneStart(intakes: intakes, now: now))
        #expect(berlin.component(.day, from: start) == 19)
        // 160 · 0.5^(t/5h) = 50 → t = 5 h · log2(3.2) ≈ 8 h 23.4 min after 21:30 → 05:53:25
        #expect(clock(start) == "05:54")
    }

    @Test func sleepZoneAcrossFallBack() {
        // 25.10.2026, clocks go back at 03:00. 8 h 23 min after 21:30 is 04:53:25 wall clock (not 05:53).
        let intakes = [Intake(date: date(2026, 10, 24, 21, 30), milligrams: 160)]
        let start = try! #require(forecast.sleepZoneStart(intakes: intakes, now: date(2026, 10, 24, 22, 0)))
        #expect(clock(start) == "04:54")
    }

    @Test func sleepZoneAcrossSpringForward() {
        // 29.03.2026, clocks go forward at 02:00. 8 h 23 min after 21:30 is 06:53:25 wall clock.
        let intakes = [Intake(date: date(2026, 3, 28, 21, 30), milligrams: 160)]
        let start = try! #require(forecast.sleepZoneStart(intakes: intakes, now: date(2026, 3, 28, 22, 0)))
        #expect(clock(start) == "06:54")
    }

    // MARK: Deadline

    @Test func matchesDesignReferenceDeadline() {
        let bedtime = date(2026, 12, 18, 23, 30)
        let latest = try! #require(reference.latestIntake(intakes: referenceIntakes, now: referenceNow, bedtime: bedtime))
        // Exact 15:54:43 → minute 15:54 → shown rounded down to 5 min: 15:50.
        #expect(clock(latest) == "15:54")
        #expect(clock(latest.roundedDown(toMultipleOf: 300)) == "15:50")
    }

    @Test func noEntriesAllowsCoffeeUntilWellBeforeBed() {
        let now = date(2026, 12, 18, 9, 0)
        let bedtime = date(2026, 12, 18, 23, 0)
        let latest = try! #require(forecast.latestIntake(intakes: [], now: now, bedtime: bedtime))
        // An 80 mg espresso needs ≈ 3 h 24 min to fall below 50 mg.
        #expect(clock(latest) == "19:36")
    }

    @Test func tooMuchCaffeineMeansNoMoreCoffee() {
        let now = date(2026, 12, 18, 18, 0)
        let intakes = [Intake(date: date(2026, 12, 18, 17, 0), milligrams: 300)]
        #expect(forecast.latestIntake(intakes: intakes, now: now, bedtime: date(2026, 12, 18, 23, 0)) == nil)
    }

    @Test func pastBedtimeMeansNoDeadline() {
        let now = date(2026, 12, 18, 23, 30)
        #expect(forecast.latestIntake(intakes: [], now: now, bedtime: date(2026, 12, 18, 23, 0)) == nil)
    }

    @Test func tinyProbeFitsUntilBedtime() {
        let now = date(2026, 12, 18, 20, 0)
        let bedtime = date(2026, 12, 18, 23, 0)
        #expect(forecast.latestIntake(milligrams: 3, intakes: [], now: now, bedtime: bedtime) == bedtime)
    }

    @Test func deadlineWithBedtimeAfterMidnight() {
        let now = date(2026, 12, 18, 21, 0)
        let bedtime = date(2026, 12, 19, 0, 30)
        let latest = try! #require(forecast.latestIntake(milligrams: 30, intakes: [], now: now, bedtime: bedtime))
        #expect(latest == bedtime) // 30 mg never reaches 50 mg
        // An espresso needs ≈ 3 h 23.4 min: 21:06 → 00:29:25 still fits, 21:07 does not.
        let espresso = try! #require(forecast.latestIntake(intakes: [], now: now, bedtime: bedtime))
        #expect(clock(espresso) == "21:06")
    }

    @Test func slowerMetabolismMovesDeadlineEarlier() {
        let now = date(2026, 12, 18, 9, 0)
        let bedtime = date(2026, 12, 18, 23, 0)
        let fast = SleepForecast(curve: CaffeineCurve(halfLifeHours: 3)).latestIntake(intakes: [], now: now, bedtime: bedtime)!
        let slow = SleepForecast(curve: CaffeineCurve(halfLifeHours: 7)).latestIntake(intakes: [], now: now, bedtime: bedtime)!
        #expect(fast > slow)
    }

    // MARK: Rounding

    @Test func roundingToFiveMinutesWorksInAnyTimeZone() {
        let exact = date(2026, 12, 18, 20, 16, 0)
        #expect(clock(exact.roundedUp(toMultipleOf: 300)) == "20:20")
        #expect(clock(exact.roundedDown(toMultipleOf: 300)) == "20:15")
        #expect(exact.roundedUp(toMultipleOf: 60) == exact)
    }
}
