import Foundation

/// Forward-looking statements derived from the caffeine curve:
/// "Schlafzone ab 20:20" and "Ein Espresso geht noch bis 15:50".
public struct SleepForecast: Hashable, Sendable {
    /// Default sleep threshold in milligrams.
    public static let defaultThreshold: Double = 50
    /// Default size of "one more drink" used for the deadline (an espresso).
    public static let defaultProbeMilligrams: Double = 80
    /// How far ahead the forecast looks before giving up.
    public static let defaultHorizon: TimeInterval = 48 * 3600

    public var curve: CaffeineCurve
    /// Level below which a person is considered to be in the sleep zone.
    public var threshold: Double
    public var horizon: TimeInterval

    public init(
        curve: CaffeineCurve,
        threshold: Double = SleepForecast.defaultThreshold,
        horizon: TimeInterval = SleepForecast.defaultHorizon
    ) {
        self.curve = curve
        self.threshold = max(0, threshold)
        self.horizon = max(0, horizon)
    }

    // MARK: Sleep zone

    /// The earliest moment from which the level stays below ``threshold`` for good.
    ///
    /// - Returns: `now` when the person already is (and stays) in the sleep zone, the
    ///   crossing time rounded up to the next full minute otherwise, or `nil` if the
    ///   level does not drop below the threshold within ``horizon``.
    ///
    /// Unlike a naive "first time below the threshold", a drink that has just been logged and
    /// is still being absorbed does not count as "already in the sleep zone": the curve is
    /// scanned until every intake is fully absorbed, after which it can only fall.
    public func sleepZoneStart(intakes: [Intake], now: Date) -> Date? {
        let end = now.addingTimeInterval(horizon)
        let settled = min(curve.settledDate(after: now, intakes: intakes), end)

        // Phase 1 (now … settled): the curve can only rise inside an absorption window and
        // falls everywhere else. Sampling `now`, every absorption window minute by minute and
        // `settled` therefore finds the last moment at or above the threshold.
        let samples = phaseOneSamples(intakes: intakes, now: now, settled: settled)
        let levels = samples.map { curve.level(at: $0, intakes: intakes) }

        // Phase 2 (settled … end): the curve is monotonically falling.
        if let last = levels.last, last >= threshold {
            guard curve.level(at: end, intakes: intakes) < threshold else { return nil }
            return firstMinuteBelow(intakes: intakes, from: settled, to: end)
        }

        guard let index = levels.lastIndex(where: { $0 >= threshold }) else { return now }
        return firstMinuteBelow(intakes: intakes, from: samples[index], to: samples[index + 1])
    }

    private func phaseOneSamples(intakes: [Intake], now: Date, settled: Date) -> [Date] {
        var samples: [Date] = [now]
        if settled > now {
            for intake in intakes where intake.milligrams > 0 {
                let windowStart = max(now, intake.date)
                let windowEnd = min(settled, intake.date.addingTimeInterval(CaffeineCurve.absorptionDuration))
                guard windowEnd > windowStart else { continue }
                var probe = windowStart
                while probe < windowEnd {
                    samples.append(probe)
                    probe = probe.addingTimeInterval(60)
                }
                samples.append(windowEnd)
            }
            samples.append(settled)
        }
        return Array(Set(samples)).sorted()
    }

    /// Whether the person is in the sleep zone at `now` and will stay there.
    public func isInSleepZone(intakes: [Intake], now: Date) -> Bool {
        sleepZoneStart(intakes: intakes, now: now) == now
    }

    // MARK: Deadline

    /// The latest moment, between `now` and `bedtime`, at which one more drink of
    /// `milligrams` still lets the sleep zone begin no later than `bedtime`.
    ///
    /// - Returns: `nil` if even a drink right now would push the sleep zone past bedtime, or
    ///   if bedtime has already passed. The result has minute precision (rounded down).
    public func latestIntake(
        milligrams: Double = SleepForecast.defaultProbeMilligrams,
        intakes: [Intake],
        now: Date,
        bedtime: Date
    ) -> Date? {
        guard bedtime > now else { return nil }

        func fits(_ date: Date) -> Bool {
            guard let start = sleepZoneStart(intakes: intakes + [Intake(date: date, milligrams: milligrams)], now: now) else {
                return false
            }
            return start <= bedtime
        }

        guard fits(now) else { return nil }
        if fits(bedtime) { return bedtime }

        // A later drink never lets the sleep zone start earlier, so binary search on minutes.
        var low = 0
        var high = Int(bedtime.timeIntervalSince(now) / 60)
        while high - low > 1 {
            let mid = (low + high) / 2
            if fits(now.addingTimeInterval(Double(mid) * 60)) { low = mid } else { high = mid }
        }
        return now.addingTimeInterval(Double(low) * 60)
    }

    // MARK: Helpers

    /// First full minute in `(from, to]` with a level below the threshold, assuming the
    /// curve is falling across that interval.
    private func firstMinuteBelow(intakes: [Intake], from: Date, to: Date) -> Date {
        var low = from          // level >= threshold
        var high = to           // level < threshold
        while high.timeIntervalSince(low) > 1 {
            let mid = low.addingTimeInterval(high.timeIntervalSince(low) / 2)
            if curve.level(at: mid, intakes: intakes) >= threshold { low = mid } else { high = mid }
        }
        return high.roundedUp(toMultipleOf: 60)
    }
}

extension Date {
    /// Rounds up to the next multiple of `interval` seconds in absolute time.
    ///
    /// All time-zone offsets in use are multiples of 15 minutes, so rounding to 1, 5 or 15
    /// minutes in absolute time yields the same wall-clock result in every time zone.
    public func roundedUp(toMultipleOf interval: TimeInterval) -> Date {
        let value = timeIntervalSinceReferenceDate
        let rounded = (value / interval).rounded(.up) * interval
        return Date(timeIntervalSinceReferenceDate: rounded)
    }

    /// Rounds down to the previous multiple of `interval` seconds in absolute time.
    public func roundedDown(toMultipleOf interval: TimeInterval) -> Date {
        let value = timeIntervalSinceReferenceDate
        let rounded = (value / interval).rounded(.down) * interval
        return Date(timeIntervalSinceReferenceDate: rounded)
    }
}
