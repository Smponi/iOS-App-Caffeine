import CaffeineModel
import Foundation
import Testing

@Suite("CaffeineCurve")
struct CaffeineCurveTests {
    let curve = CaffeineCurve()
    let t0 = date(2026, 12, 17, 8, 0)

    @Test func noEntriesMeansNoCaffeine() {
        #expect(curve.level(at: t0, intakes: []) == 0)
        #expect(curve.pending(at: t0, intakes: []) == 0)
    }

    @Test func futureEntriesDoNotCount() {
        let future = [Intake(date: t0.addingTimeInterval(600), milligrams: 80)]
        #expect(curve.level(at: t0, intakes: future) == 0)
        #expect(curve.pending(at: t0, intakes: future) == 0)
        // …but they do once they happen.
        #expect(curve.level(at: t0.addingTimeInterval(3600), intakes: future) > 0)
    }

    @Test func entryAtExactlyNowHasNotStartedYet() {
        let intakes = [Intake(date: t0, milligrams: 80)]
        #expect(curve.level(at: t0, intakes: intakes) == 0)
        #expect(curve.pending(at: t0, intakes: intakes) == 80)
    }

    @Test func absorptionIsLinearOver45Minutes() {
        let intakes = [Intake(date: t0, milligrams: 100)]
        let half = t0.addingTimeInterval(22.5 * 60)
        let expected = 100 * 0.5 * exp2(-(22.5 * 60) / curve.halfLife)
        #expect(curve.level(at: half, intakes: intakes).isClose(to: expected))
        #expect(curve.pending(at: half, intakes: intakes).isClose(to: 50))
        #expect(curve.pending(at: t0.addingTimeInterval(45 * 60), intakes: intakes) == 0)
    }

    @Test func levelHalvesAfterOneHalfLife() {
        let intakes = [Intake(date: t0, milligrams: 120)]
        let level = curve.level(at: t0.addingTimeInterval(5 * 3600), intakes: intakes)
        #expect(level.isClose(to: 60))
    }

    @Test("Half-life is clamped to 3…7 h", arguments: [
        (1.0, 3.0), (3.0, 3.0), (4.5, 4.5), (7.0, 7.0), (12.0, 7.0), (.nan, 5.0), (.infinity, 5.0),
    ])
    func halfLifeIsClamped(input: Double, expectedHours: Double) {
        #expect(CaffeineCurve(halfLifeHours: input).halfLife == expectedHours * 3600)
    }

    @Test func negativeAmountsAreIgnored() {
        let intakes = [Intake(date: t0, milligrams: -80)]
        #expect(curve.level(at: t0.addingTimeInterval(3600), intakes: intakes) == 0)
        #expect(curve.pending(at: t0.addingTimeInterval(60), intakes: intakes) == 0)
    }

    @Test func contributionsAddUp() {
        let a = Intake(date: t0, milligrams: 80)
        let b = Intake(date: t0.addingTimeInterval(2 * 3600), milligrams: 120)
        let at = t0.addingTimeInterval(4 * 3600)
        let sum = curve.contribution(of: a, at: at) + curve.contribution(of: b, at: at)
        #expect(curve.level(at: at, intakes: [a, b]).isClose(to: sum))
    }

    @Test func matchesDesignReference() {
        // Canvas "Jetzt · Nachmittag": 07:30 120 mg, 10:15 80 mg, 13:00 80 mg, half-life 4 h, now 15:20 → 117 mg.
        let reference = CaffeineCurve(halfLifeHours: 4)
        let intakes = [
            Intake(date: date(2026, 12, 18, 7, 30), milligrams: 120),
            Intake(date: date(2026, 12, 18, 10, 15), milligrams: 80),
            Intake(date: date(2026, 12, 18, 13, 0), milligrams: 80),
        ]
        #expect(Int(reference.level(at: date(2026, 12, 18, 15, 20), intakes: intakes).rounded()) == 117)
    }

    @Test func crossingMidnightUsesElapsedTime() {
        let intakes = [Intake(date: date(2026, 12, 17, 23, 30), milligrams: 100)]
        let afterMidnight = date(2026, 12, 18, 4, 30) // exactly 5 h later
        #expect(curve.level(at: afterMidnight, intakes: intakes).isClose(to: 50))
    }

    @Test func springForwardUsesRealElapsedTime() {
        // 29.03.2026: 02:00 → 03:00 in Berlin. 01:30 → 06:30 wall clock is only 4 h of real time.
        let intakes = [Intake(date: date(2026, 3, 29, 1, 30), milligrams: 100)]
        let level = curve.level(at: date(2026, 3, 29, 6, 30), intakes: intakes)
        #expect(level.isClose(to: 100 * exp2(-4.0 / 5.0)))
    }

    @Test func fallBackUsesRealElapsedTime() {
        // 25.10.2026: 03:00 → 02:00 in Berlin. 00:30 → 04:30 wall clock is 5 h of real time.
        let intakes = [Intake(date: date(2026, 10, 25, 0, 30), milligrams: 100)]
        let level = curve.level(at: date(2026, 10, 25, 4, 30), intakes: intakes)
        #expect(level.isClose(to: 50))
    }

    @Test func samplesCoverTheWholeRange() {
        let start = date(2026, 12, 18, 5, 0)
        let end = date(2026, 12, 19, 1, 0)
        let samples = curve.samples(from: start, to: end, step: 15 * 60, intakes: [])
        #expect(samples.count == 81)
        #expect(samples.first?.date == start)
        #expect(samples.last?.date == end)
        #expect(samples.allSatisfy { $0.level == 0 })
    }

    @Test func samplesWithInvalidRangeReturnASinglePoint() {
        let samples = curve.samples(from: t0, to: t0, step: 60, intakes: [])
        #expect(samples.count == 1)
    }
}
