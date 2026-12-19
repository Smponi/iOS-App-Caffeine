import CaffeineModel
import Foundation

/// Everything "Jetzt", the widgets, the Live Activity and Siri say about the present moment
/// (REDESIGN § 5.1), computed once from the intakes and the settings.
///
/// Pure and `Sendable`: the app computes it once per minute, the widget provider once per
/// timeline entry.
public struct NowStatus: Hashable, Sendable {
    /// Minimum still-absorbing amount that is worth showing as "+N im Anflug".
    public static let pendingDisplayThreshold = 5.0
    /// Granularity of the times the app says out loud.
    public static let displayRounding: TimeInterval = 5 * 60

    public var now: Date
    /// Active caffeine right now, in mg.
    public var level: Double
    /// Caffeine consumed but not yet absorbed ("im Anflug"), in mg.
    public var pending: Double
    /// Milligrams consumed on the current calendar day.
    public var todayTotal: Int
    public var dailyLimit: Int
    /// `true` if the level is below the sleep threshold now and stays there.
    public var isInSleepZone: Bool
    /// When the sleep zone begins, rounded up to 5 minutes; `now` when already in it;
    /// `nil` if it does not begin within the forecast horizon.
    public var sleepZoneStart: Date?
    /// The latest time one more espresso still fits before bedtime, rounded down to 5 minutes.
    public var deadline: Date?
    /// Bedtime ending the current logical day.
    public var bedtime: Date
    public var phase: DayPhase
    public var headline: Headline

    /// The sentence under the number. The app turns each case into localized copy.
    public enum Headline: Hashable, Sendable {
        /// "Heute 460 mg – mehr als dein Limit von 400."
        case overLimit(total: Int, limit: Int)
        /// "Guten Morgen. Wie fühlst du dich?" with Müde · Okay · Erholt.
        case morningQuestion
        /// Evening: "Du bist in der Schlafzone. Schlaf gut."
        case inSleepZone
        /// Evening: "Schlafzone ab 23:20 – rechtzeitig vor dem Schlafen."
        case sleepZoneBeforeBedtime(Date)
        /// Evening: "Schlafzone ab 00:40 – etwas nach deiner Bettzeit."
        case sleepZoneAfterBedtime(Date)
        /// Day: "Schlafzone ab 20:20. Ein Espresso geht noch bis 15:50."
        case sleepZoneAndDeadline(Date, deadline: Date)
        /// Day: "Schlafzone ab 20:20. Für heute reicht es mit Koffein."
        case sleepZoneNoMoreCaffeine(Date)
        /// Day, already in the sleep zone: "Ein Espresso geht noch bis 17:10."
        case deadlineOnly(Date)
        /// Day, in the sleep zone, nothing fits before bedtime: "Für heute reicht es mit Koffein."
        case noMoreCaffeine
        /// The level does not fall below the threshold within the forecast horizon.
        case sleepZoneNotInSight
    }

    public var showsPending: Bool { pending >= Self.pendingDisplayThreshold }

    /// Remaining milligrams until the limit (negative when over), or `nil` without a limit.
    public var remainingToLimit: Int? { dailyLimit > 0 ? dailyLimit - todayTotal : nil }

    /// - Parameters:
    ///   - intakes: Intakes of at least the last 24 hours (older ones contribute nothing).
    ///   - lastNightAnswered: Whether the night that ended this morning already has a felt quality.
    public static func compute(
        intakes: [Intake],
        now: Date,
        settings: SettingsSnapshot,
        lastNightAnswered: Bool,
        calendar: Calendar = .current
    ) -> NowStatus {
        let curve = settings.curve
        let forecast = settings.forecast
        let level = curve.level(at: now, intakes: intakes)
        let pending = curve.pending(at: now, intakes: intakes)
        let total = Int(DailyStats.total(of: intakes, onDayContaining: now, calendar: calendar).rounded())

        let rawStart = forecast.sleepZoneStart(intakes: intakes, now: now)
        let inZone = rawStart == now
        let start = inZone ? now : rawStart?.roundedUp(toMultipleOf: displayRounding)

        let bedtime = settings.bedtime.date(endingDayContaining: now, calendar: calendar)
        let deadline = forecast.latestIntake(intakes: intakes, now: now, bedtime: bedtime)
            .map { $0.roundedDown(toMultipleOf: displayRounding) }
            .flatMap { $0 >= now.roundedDown(toMultipleOf: 60) ? $0 : nil }

        let phase = DayPhase.at(now, bedtime: settings.bedtime, calendar: calendar)
        let headline: Headline
        if settings.dailyLimitMg > 0, total > settings.dailyLimitMg {
            headline = .overLimit(total: total, limit: settings.dailyLimitMg)
        } else if phase == .morning, !lastNightAnswered {
            headline = .morningQuestion
        } else if phase == .evening || phase == .night {
            if inZone {
                headline = .inSleepZone
            } else if let start {
                headline = start <= bedtime ? .sleepZoneBeforeBedtime(start) : .sleepZoneAfterBedtime(start)
            } else {
                headline = .sleepZoneNotInSight
            }
        } else if inZone {
            headline = deadline.map(Headline.deadlineOnly) ?? .noMoreCaffeine
        } else if let start {
            headline = deadline.map { .sleepZoneAndDeadline(start, deadline: $0) } ?? .sleepZoneNoMoreCaffeine(start)
        } else {
            headline = .sleepZoneNotInSight
        }

        return NowStatus(
            now: now,
            level: level,
            pending: pending,
            todayTotal: total,
            dailyLimit: settings.dailyLimitMg,
            isInSleepZone: inZone,
            sleepZoneStart: start,
            deadline: deadline,
            bedtime: bedtime,
            phase: phase,
            headline: headline
        )
    }
}

/// The span the caffeine line covers: 05:00 of the logical day until 01:00 the next morning.
public enum LineWindow {
    public static let endHour = 1

    public static func interval(containing date: Date, calendar: Calendar = .current) -> DateInterval {
        let start = Bedtime.logicalDayStart(containing: date, calendar: calendar)
        let nextMidnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: start))
            ?? start.addingTimeInterval(19 * 3600)
        let end = calendar.date(bySettingHour: endHour, minute: 0, second: 0, of: nextMidnight)
            ?? start.addingTimeInterval(20 * 3600)
        return DateInterval(start: start, end: max(end, start.addingTimeInterval(3600)))
    }

    /// The line window of the calendar day `day` (used by the history: one line per day).
    public static func interval(forCalendarDay day: Date, calendar: Calendar = .current) -> DateInterval {
        let midnight = calendar.startOfDay(for: day)
        let five = calendar.date(bySettingHour: Bedtime.dayStartHour, minute: 0, second: 0, of: midnight) ?? midnight
        return interval(containing: five, calendar: calendar)
    }
}
