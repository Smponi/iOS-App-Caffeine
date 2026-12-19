import CaffeineModel
import Foundation

/// What caffeine does to the person's sleep, from their own data (REDESIGN § 5.7, § 8.7).
///
/// Every candidate splits the tracked days that have a night into two groups by one caffeine
/// factor and compares how those nights went. A candidate only counts if more caffeine goes
/// with worse sleep, both groups are large enough, the difference matters in daily life and
/// it is unlikely to be noise (Welch's t ≥ 2). The strongest one wins. It is a pattern in the
/// person's data – the copy says so – never a medical claim.
public enum Insights {
    /// Nights with sleep data needed before Beanline says anything about sleep (~2 weeks).
    public static let minimumNights = 14
    /// Nights each side of a comparison needs.
    public static let minimumGroup = 4
    /// Only recent nights count; habits change.
    public static let lookbackDays = 90
    /// Smallest difference in felt quality worth a sentence (Müde 0 · Okay 0.5 · Erholt 1).
    public static let minimumQualityDifference = 0.15
    /// Smallest difference in sleep duration worth a sentence.
    public static let minimumDurationDifference = 15.0
    /// Welch's t a difference needs, roughly a 95 % chance that it is not noise.
    public static let minimumT = 2.0
    /// The earliest "last coffee after …" worth saying.
    public static let minimumLastDrinkHour = 12

    /// The caffeine side of a comparison.
    public enum Factor: Hashable, Sendable {
        /// Caffeine from `cutoff` on (eight hours before bedtime), as an hour of the day.
        case lateCaffeine(hour: Int)
        /// The last caffeinated drink at or after this hour (the person's median).
        case lastDrink(hour: Int)
        /// More than this many milligrams that day (the person's median, in 50 mg steps).
        case dailyTotal(milligrams: Int)
        /// More than the sleep threshold still in the body when falling asleep.
        case levelAtBedtime(milligrams: Int)
    }

    /// The sleep side of a comparison.
    public enum Outcome: Hashable, Sendable {
        /// Felt quality was lower (mean score difference, 0…1).
        case quality(difference: Double)
        /// Sleep was shorter by this many minutes (Apple Health).
        case duration(minutes: Int)
    }

    public struct Insight: Hashable, Sendable {
        public var factor: Factor
        public var outcome: Outcome
        /// Nights in the comparison (both groups).
        public var nights: Int
        /// Welch's t of the difference; larger is clearer.
        public var strength: Double
    }

    public enum Result: Hashable, Sendable {
        /// Fewer than ``minimumNights`` tracked days with a night so far.
        case notEnoughData(nights: Int)
        /// Enough nights, but nothing that clearly links caffeine with worse sleep.
        case noClearPattern(nights: Int)
        case insight(Insight)
    }

    // MARK: Analysis

    /// One night with the caffeine facts of the day before it.
    struct Sample {
        var hadLateCaffeine: Bool
        var lastCaffeineMinutes: Int?
        var total: Double
        var levelAtBedtime: Double
        var quality: Double?
        var durationMinutes: Double?
    }

    public static func analyze(
        records: [Date: DayRecord],
        today: Date,
        settings: SettingsSnapshot,
        calendar: Calendar = .current
    ) -> Result {
        let samples = samples(records: records, today: today, settings: settings, calendar: calendar)
        guard samples.count >= minimumNights else { return .notEnoughData(nights: samples.count) }

        let cutoffHour = calendar.component(.hour, from: DayRecords.lateCutoff(on: today, bedtime: settings.bedtime, calendar: calendar))
        var candidates: [(Factor, (Sample) -> Bool?)] = [
            (.lateCaffeine(hour: cutoffHour), { $0.hadLateCaffeine }),
            (.levelAtBedtime(milligrams: settings.sleepThresholdMg), { $0.levelAtBedtime > Double(settings.sleepThresholdMg) }),
        ]
        if let median = median(samples.map(\.total)), median >= 50 {
            let milligrams = Int((median / 50).rounded()) * 50
            candidates.append((.dailyTotal(milligrams: milligrams), { $0.total > Double(milligrams) }))
        }
        // "Last coffee after 9 am" would be true to the data but meaningless as advice, so the
        // person's usual last-coffee time only counts from noon on.
        let lastTimes = samples.compactMap(\.lastCaffeineMinutes)
        if let median = median(lastTimes.map(Double.init)) {
            let hour = Int((median / 60).rounded())
            if hour >= minimumLastDrinkHour, hour != cutoffHour {
                candidates.append((.lastDrink(hour: hour), { sample in sample.lastCaffeineMinutes.map { $0 >= hour * 60 } }))
            }
        }

        var best: Insight?
        for (factor, isHigh) in candidates {
            for insight in compare(samples, factor: factor, isHigh: isHigh) where insight.strength > (best?.strength ?? 0) {
                best = insight
            }
        }
        return best.map(Result.insight) ?? .noClearPattern(nights: samples.count)
    }

    static func samples(records: [Date: DayRecord], today: Date, settings: SettingsSnapshot, calendar: Calendar) -> [Sample] {
        let todayStart = calendar.startOfDay(for: today)
        let earliest = calendar.date(byAdding: .day, value: -lookbackDays, to: todayStart) ?? todayStart
        let curve = settings.curve
        return records.values
            .filter { $0.day >= earliest && $0.day < todayStart && $0.isTracked && ($0.night?.hasData ?? false) }
            .sorted { $0.day < $1.day }
            .map { record in
                let previous = calendar.date(byAdding: .day, value: -1, to: record.day).flatMap { records[$0] }
                let cutoff = DayRecords.lateCutoff(on: record.day, bedtime: settings.bedtime, calendar: calendar)
                let last = record.lastCaffeine.map { calendar.dateComponents([.hour, .minute], from: $0) }
                return Sample(
                    hadLateCaffeine: record.hasLateCaffeine(cutoff: cutoff),
                    lastCaffeineMinutes: last.map { ($0.hour ?? 0) * 60 + ($0.minute ?? 0) },
                    total: record.total,
                    levelAtBedtime: DayRecords.levelAtBedtime(of: record, previous: previous, bedtime: settings.bedtime, curve: curve, calendar: calendar),
                    quality: record.night?.quality.map(score),
                    durationMinutes: record.night?.durationMinutes.map(Double.init)
                )
            }
    }

    /// Felt quality as a number: Müde 0 · Okay 0.5 · Erholt 1.
    static func score(_ quality: SleepQuality) -> Double {
        switch quality {
        case .bad: 0
        case .medium: 0.5
        case .good: 1
        }
    }

    /// Quality and duration comparisons for one factor that pass every bar.
    static func compare(_ samples: [Sample], factor: Factor, isHigh: (Sample) -> Bool?) -> [Insight] {
        var result: [Insight] = []
        let split = samples.compactMap { sample in isHigh(sample).map { (sample, $0) } }

        let quality = split.compactMap { sample, high in sample.quality.map { ($0, high) } }
        if let test = welch(quality), test.difference >= minimumQualityDifference, test.t >= minimumT {
            result.append(Insight(factor: factor, outcome: .quality(difference: test.difference), nights: quality.count, strength: test.t))
        }
        let duration = split.compactMap { sample, high in sample.durationMinutes.map { ($0, high) } }
        if let test = welch(duration), test.difference >= minimumDurationDifference, test.t >= minimumT {
            result.append(Insight(factor: factor, outcome: .duration(minutes: Int(test.difference.rounded())), nights: duration.count, strength: test.t))
        }
        return result
    }

    /// Mean of the low group minus mean of the high group (positive = the high-caffeine
    /// group slept worse) and Welch's t of that difference; `nil` if a group is too small.
    static func welch(_ values: [(value: Double, high: Bool)]) -> (difference: Double, t: Double)? {
        let high = values.filter(\.high).map(\.value)
        let low = values.filter { !$0.high }.map(\.value)
        guard high.count >= minimumGroup, low.count >= minimumGroup else { return nil }
        let difference = mean(low) - mean(high)
        let standardError = (variance(low) / Double(low.count) + variance(high) / Double(high.count)).squareRoot()
        // Identical values within both groups: the difference is as clear as it gets.
        let t = standardError > 0 ? difference / standardError : (difference > 0 ? .greatestFiniteMagnitude : 0)
        return (difference, t)
    }

    static func mean(_ values: [Double]) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    /// Sample variance (n − 1).
    static func variance(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }
        let m = mean(values)
        return values.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(values.count - 1)
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2
    }

    // MARK: Copy

    /// The sentence for the week summary ("Nach Kaffee ab 15 Uhr schläfst du schlechter.").
    public static func sentence(for result: Result, calendar: Calendar = .current) -> String {
        switch result {
        case .notEnoughData(let nights):
            if nights == 0 {
                return String(localized: "Rate your nights, and Beanline will show what caffeine does to your sleep.", bundle: .beanlineKit, comment: "Insight placeholder when no night has sleep data yet")
            }
            let remaining = minimumNights - nights
            return String(localized: "In \(remaining) more nights, Beanline will show what caffeine does to your sleep.", bundle: .beanlineKit, comment: "Insight placeholder; the number counts nights with sleep data still needed")
        case .noClearPattern:
            return String(localized: "No clear link between caffeine and your sleep so far.", bundle: .beanlineKit, comment: "Insight when there is enough data but no clear pattern")
        case .insight(let insight):
            return sentence(for: insight, calendar: calendar)
        }
    }

    static func sentence(for insight: Insight, calendar: Calendar) -> String {
        switch (insight.factor, insight.outcome) {
        case (.lateCaffeine(let hour), .quality):
            String(localized: "After caffeine from \(hourText(hour, calendar)) on, you sleep worse.", bundle: .beanlineKit, comment: "Insight; the time is an hour like '3 PM' / '15 Uhr'")
        case (.lateCaffeine(let hour), .duration(let minutes)):
            String(localized: "After caffeine from \(hourText(hour, calendar)) on, you sleep \(minutes) minutes less.", bundle: .beanlineKit, comment: "Insight; an hour like '3 PM', then minutes of sleep")
        case (.lastDrink(let hour), .quality):
            String(localized: "When your last coffee is after \(hourText(hour, calendar)), you sleep worse.", bundle: .beanlineKit, comment: "Insight; the time is an hour like '2 PM' / '14 Uhr'")
        case (.lastDrink(let hour), .duration(let minutes)):
            String(localized: "When your last coffee is after \(hourText(hour, calendar)), you sleep \(minutes) minutes less.", bundle: .beanlineKit, comment: "Insight; an hour like '2 PM', then minutes of sleep")
        case (.dailyTotal(let milligrams), .quality):
            String(localized: "On days with more than \(milligrams) mg, you sleep worse.", bundle: .beanlineKit, comment: "Insight; milligrams per day")
        case (.dailyTotal(let milligrams), .duration(let minutes)):
            String(localized: "On days with more than \(milligrams) mg, you sleep \(minutes) minutes less.", bundle: .beanlineKit, comment: "Insight; milligrams per day, then minutes of sleep")
        case (.levelAtBedtime(let milligrams), .quality):
            String(localized: "When you go to bed with more than \(milligrams) mg in you, you sleep worse.", bundle: .beanlineKit, comment: "Insight; milligrams still active at bedtime (the sleep threshold)")
        case (.levelAtBedtime(let milligrams), .duration(let minutes)):
            String(localized: "When you go to bed with more than \(milligrams) mg in you, you sleep \(minutes) minutes less.", bundle: .beanlineKit, comment: "Insight; milligrams at bedtime, then minutes of sleep")
        }
    }

    /// "Based on 38 of your nights – a pattern, not a medical finding."
    public static func footnote(for result: Result) -> String? {
        guard case .insight(let insight) = result else { return nil }
        return String(localized: "Based on \(insight.nights) of your nights – a pattern in your data, not a medical finding.", bundle: .beanlineKit, comment: "Small print under an insight")
    }

    /// "15 Uhr" / "3 PM"
    static func hourText(_ hour: Int, _ calendar: Calendar) -> String {
        let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: Date(timeIntervalSinceReferenceDate: 0)) ?? .now
        var style = Date.FormatStyle.dateTime.hour()
        style.timeZone = calendar.timeZone
        if let locale = calendar.locale { style.locale = locale }
        return date.formatted(style)
    }
}
