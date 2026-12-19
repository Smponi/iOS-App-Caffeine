import Foundation

/// The light of the day that Beanline's atmosphere follows (REDESIGN § 3.1).
///
/// | Phase   | Default (bedtime 23:00) |
/// |---------|-------------------------|
/// | morning | 05–11                   |
/// | day     | 11–18                   |
/// | evening | 18–22 (bedtime − 5 h … bedtime − 1 h) |
/// | night   | 22–05 (bedtime − 1 h … 05:00) |
///
/// Evening and night move with the person's bedtime: whoever sleeps at 21:00 gets dusk earlier.
public enum DayPhase: Int, CaseIterable, Hashable, Sendable, Codable {
    case morning
    case day
    case evening
    case night

    /// Length of the cross-fade between two phases.
    public static let transitionDuration: TimeInterval = 60 * 60

    /// The phase at `date`.
    public static func at(_ date: Date, bedtime: Bedtime, calendar: Calendar) -> DayPhase {
        let boundaries = Self.boundaries(forDayContaining: date, bedtime: bedtime, calendar: calendar)
        switch date {
        case ..<boundaries.day: return .morning
        case ..<boundaries.evening: return .day
        case ..<boundaries.night: return .evening
        default: return .night
        }
    }

    /// The phase at `date` together with the next phase and how far the cross-fade towards it
    /// has progressed (0…1). The fade runs during the last ``transitionDuration`` of a phase, so
    /// the light never jumps.
    public static func blend(at date: Date, bedtime: Bedtime, calendar: Calendar) -> Blend {
        let b = Self.boundaries(forDayContaining: date, bedtime: bedtime, calendar: calendar)
        let phase = at(date, bedtime: bedtime, calendar: calendar)
        let end: Date
        switch phase {
        case .morning: end = b.day
        case .day: end = b.evening
        case .evening: end = b.night
        case .night: end = b.nextMorning
        }
        let next = DayPhase(rawValue: (phase.rawValue + 1) % DayPhase.allCases.count) ?? .morning
        let remaining = end.timeIntervalSince(date)
        let fraction = remaining >= transitionDuration ? 0 : 1 - max(0, remaining) / transitionDuration
        return Blend(phase: phase, next: next, fraction: fraction)
    }

    public struct Blend: Hashable, Sendable {
        public var phase: DayPhase
        public var next: DayPhase
        /// 0 = fully `phase`, 1 = fully `next`.
        public var fraction: Double

        public init(phase: DayPhase, next: DayPhase, fraction: Double) {
            self.phase = phase
            self.next = next
            self.fraction = fraction
        }
    }

    struct Boundaries {
        var day: Date
        var evening: Date
        var night: Date
        var nextMorning: Date
    }

    static func boundaries(forDayContaining date: Date, bedtime: Bedtime, calendar: Calendar) -> Boundaries {
        let morning = Bedtime.logicalDayStart(containing: date, calendar: calendar)
        let midnight = calendar.startOfDay(for: morning)
        let day = calendar.date(bySettingHour: 11, minute: 0, second: 0, of: midnight) ?? morning.addingTimeInterval(6 * 3600)
        let nextMidnight = calendar.date(byAdding: .day, value: 1, to: midnight) ?? midnight.addingTimeInterval(86_400)
        let nextMorning = calendar.date(bySettingHour: Bedtime.dayStartHour, minute: 0, second: 0, of: nextMidnight)
            ?? morning.addingTimeInterval(86_400)
        let bed = bedtime.date(endingDayContaining: date, calendar: calendar)
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: midnight) ?? day
        let evening = max(noon, bed.addingTimeInterval(-5 * 3600))
        let night = min(nextMorning, max(evening, bed.addingTimeInterval(-3600)))
        return Boundaries(day: day, evening: evening, night: night, nextMorning: nextMorning)
    }
}
