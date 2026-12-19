import CaffeineModel
import Foundation

// MARK: - CSV export

/// One row of the CSV export.
public struct ExportRow: Hashable, Sendable {
    public var date: Date
    public var drink: String
    public var milligrams: Int
    public var size: String?
    public var dailyLimitMg: Int

    public init(date: Date, drink: String, milligrams: Int, size: String?, dailyLimitMg: Int) {
        self.date = date
        self.drink = drink
        self.milligrams = milligrams
        self.size = size
        self.dailyLimitMg = dailyLimitMg
    }
}

/// RFC 4180 CSV of all entries, oldest first. Column names are English and stable, so the
/// file stays machine-readable regardless of the app language.
public enum CSVExporter {
    public static let header = ["date", "time", "drink", "caffeine_mg", "size", "daily_limit_mg"]

    public static func csv(_ rows: [ExportRow], timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var lines = [header.joined(separator: ",")]
        for row in rows.sorted(by: { $0.date < $1.date }) {
            let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: row.date)
            let day = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            let time = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
            let fields = [day, time, row.drink, String(row.milligrams), row.size ?? "", String(row.dailyLimitMg)]
            lines.append(fields.map(escape).joined(separator: ","))
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    static func escape(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}

// MARK: - Widget timeline

/// Widget timelines are precomputed: the curve is deterministic, so entries every 15 minutes
/// until the sleep zone keep widgets current without the app (REDESIGN § 6).
public enum WidgetTimelinePlanner {
    public static let interval: TimeInterval = 15 * 60
    public static let maxEntries = 96

    public struct Plan: Hashable, Sendable {
        public var dates: [Date]
        /// When WidgetKit should ask for a new timeline.
        public var reloadAfter: Date
    }

    /// - Parameters:
    ///   - sleepZoneStart: When the sleep zone begins (`now` if already in it, `nil` if not in sight).
    ///   - nextDayStart: Start of the next logical day (05:00), when the line resets.
    public static func plan(now: Date, sleepZoneStart: Date?, nextDayStart: Date) -> Plan {
        var dates = [now]
        let isInZone = sleepZoneStart.map { $0 <= now } ?? false
        if !isInZone {
            let end = sleepZoneStart ?? now.addingTimeInterval(interval * Double(maxEntries))
            var next = now.addingTimeInterval(1).roundedUp(toMultipleOf: interval)
            while next < end, dates.count < maxEntries {
                dates.append(next)
                next = next.addingTimeInterval(interval)
            }
            if let sleepZoneStart, sleepZoneStart > now, dates.count < maxEntries, !dates.contains(sleepZoneStart) {
                dates.append(sleepZoneStart)
            }
        }
        // Past the sleep zone nothing moves until the next day (or the next drink, which
        // reloads the timelines explicitly). The time-of-day light changes slowly, so an
        // hourly refresh is enough.
        let last = dates.last ?? now
        let reload = min(max(last, now).addingTimeInterval(isInZone ? 3600 : interval), max(nextDayStart, now.addingTimeInterval(60)))
        return Plan(dates: dates, reloadAfter: reload)
    }
}

// MARK: - Reminders

public enum ReminderKind: String, CaseIterable, Sendable {
    case sleepCheck
    case lastCoffee
    case tracking
}

public struct PlannedReminder: Hashable, Sendable {
    public var kind: ReminderKind
    public var date: Date

    /// e.g. `beanline.sleepCheck.2026-12-19`
    public var identifier: String {
        let c = Calendar(identifier: .gregorian).dateComponents(in: .current, from: date)
        return String(format: "beanline.%@.%04d-%02d-%02d", kind.rawValue, c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

/// Decides which notifications should be pending (REDESIGN § 5.5, "intelligent"):
/// - morning sleep check, unless last night is already rated,
/// - "last coffee" 15 minutes before the deadline,
/// - tracking reminder at 11:00, only if nothing was logged that day.
///
/// Days ahead are planned one notification per day (not repeating), so the planner can skip
/// days that need no reminder; the app replans on every change and launch.
public enum ReminderPlanner {
    public struct Inputs: Sendable {
        public var now: Date
        public var sleepCheckEnabled: Bool
        public var lastCoffeeEnabled: Bool
        public var trackingEnabled: Bool
        public var deadline: Date?
        public var loggedToday: Bool
        public var lastNightRated: Bool

        public init(
            now: Date,
            sleepCheckEnabled: Bool,
            lastCoffeeEnabled: Bool,
            trackingEnabled: Bool,
            deadline: Date?,
            loggedToday: Bool,
            lastNightRated: Bool
        ) {
            self.now = now
            self.sleepCheckEnabled = sleepCheckEnabled
            self.lastCoffeeEnabled = lastCoffeeEnabled
            self.trackingEnabled = trackingEnabled
            self.deadline = deadline
            self.loggedToday = loggedToday
            self.lastNightRated = lastNightRated
        }
    }

    public static let sleepCheckTime = (hour: 8, minute: 30)
    public static let trackingTime = (hour: 11, minute: 0)
    public static let lastCoffeeLead: TimeInterval = 15 * 60
    public static let daysAhead = 7

    public static func plan(_ inputs: Inputs, calendar: Calendar = .current) -> [PlannedReminder] {
        var result: [PlannedReminder] = []
        let today = calendar.startOfDay(for: inputs.now)
        for offset in 0..<daysAhead {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            if inputs.sleepCheckEnabled, !(offset == 0 && inputs.lastNightRated),
               let date = calendar.date(bySettingHour: sleepCheckTime.hour, minute: sleepCheckTime.minute, second: 0, of: day),
               date > inputs.now {
                result.append(PlannedReminder(kind: .sleepCheck, date: date))
            }
            if inputs.trackingEnabled, !(offset == 0 && inputs.loggedToday),
               let date = calendar.date(bySettingHour: trackingTime.hour, minute: trackingTime.minute, second: 0, of: day),
               date > inputs.now {
                result.append(PlannedReminder(kind: .tracking, date: date))
            }
        }
        if inputs.lastCoffeeEnabled, let deadline = inputs.deadline {
            let date = deadline.addingTimeInterval(-lastCoffeeLead)
            if date > inputs.now { result.append(PlannedReminder(kind: .lastCoffee, date: date)) }
        }
        return result.sorted { $0.date < $1.date }
    }
}

// MARK: - Sleep from Apple Health

public struct NightSummary: Hashable, Sendable {
    public var durationMinutes: Int
    public var bedtime: Date
    public var wakeTime: Date
}

public enum SleepNights {
    /// The window searched for a night that began on the evening of `dateStamp`: 18:00 that
    /// day until 14:00 the next day.
    public static func window(forNightStartingOn dateStamp: Date, calendar: Calendar = .current) -> DateInterval {
        let day = calendar.startOfDay(for: dateStamp)
        let start = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: day) ?? day
        let next = calendar.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
        let end = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: next) ?? next
        return DateInterval(start: start, end: end)
    }

    /// Asleep intervals (possibly overlapping, from several sources) reduced to one night:
    /// overlaps count once; bedtime is the first, wake time the last asleep moment.
    public static func summarize(_ intervals: [DateInterval]) -> NightSummary? {
        let sorted = intervals.filter { $0.duration > 0 }.sorted { $0.start < $1.start }
        guard let first = sorted.first else { return nil }
        var merged: [DateInterval] = [first]
        for interval in sorted.dropFirst() {
            let last = merged[merged.count - 1]
            if interval.start <= last.end {
                merged[merged.count - 1] = DateInterval(start: last.start, end: max(last.end, interval.end))
            } else {
                merged.append(interval)
            }
        }
        let seconds = merged.reduce(0) { $0 + $1.duration }
        return NightSummary(
            durationMinutes: Int((seconds / 60).rounded()),
            bedtime: merged[0].start,
            wakeTime: merged[merged.count - 1].end
        )
    }

    /// A bedtime suggestion from recent nights: the median time of falling asleep, rounded to
    /// 15 minutes. Times after midnight count as late evening (00:30 sorts after 23:30).
    public static func suggestedBedtime(from bedtimes: [Date], calendar: Calendar = .current) -> Bedtime? {
        guard !bedtimes.isEmpty else { return nil }
        let minutes = bedtimes.map { date -> Int in
            let c = calendar.dateComponents([.hour, .minute], from: date)
            let value = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            return value < 12 * 60 ? value + 24 * 60 : value
        }.sorted()
        let median = minutes.count % 2 == 1
            ? minutes[minutes.count / 2]
            : (minutes[minutes.count / 2 - 1] + minutes[minutes.count / 2]) / 2
        let rounded = Int((Double(median) / 15).rounded()) * 15
        return Bedtime(minutesAfterMidnight: rounded)
    }
}

// MARK: - Week summary

/// "Ruhiger als letzte Woche: 18 % weniger Koffein." – the first thing the history says.
public enum WeekSummary: Hashable, Sendable {
    /// Less caffeine per tracked day than the week before.
    case calmer(percent: Int)
    /// More caffeine per tracked day than the week before.
    case more(percent: Int)
    /// Within ±5 %.
    case similar
    /// No week before to compare with: the daily average.
    case average(milligrams: Int)
    /// Nothing tracked this week.
    case empty

    /// Compares the last 7 calendar days (including today) with the 7 before, per tracked day,
    /// so a week with fewer tracked days is not called "calmer" just for missing data.
    ///
    /// - Parameters:
    ///   - totals: Milligrams per day, keyed by start of day.
    ///   - caffeineFreeDays: Days marked caffeine-free (tracked with 0 mg).
    public static func compute(totals: [Date: Double], caffeineFreeDays: Set<Date>, today: Date, calendar: Calendar = .current) -> WeekSummary {
        func week(endingDaysAgo offset: Int) -> (total: Double, days: Int) {
            var total = 0.0
            var days = 0
            for index in 0..<7 {
                guard let day = calendar.date(byAdding: .day, value: -(offset + index), to: calendar.startOfDay(for: today)) else { continue }
                if let value = totals[day] {
                    total += value
                    days += 1
                } else if caffeineFreeDays.contains(day) {
                    days += 1
                }
            }
            return (total, days)
        }
        let this = week(endingDaysAgo: 0)
        let last = week(endingDaysAgo: 7)
        guard this.days > 0 else { return .empty }
        let thisAverage = this.total / Double(this.days)
        guard last.days > 0 else { return .average(milligrams: Int(thisAverage.rounded())) }
        let lastAverage = last.total / Double(last.days)
        guard lastAverage > 0 else { return thisAverage > 0 ? .average(milligrams: Int(thisAverage.rounded())) : .similar }
        let change = (thisAverage - lastAverage) / lastAverage * 100
        if abs(change) < 5 { return .similar }
        return change < 0 ? .calmer(percent: Int((-change).rounded())) : .more(percent: Int(change.rounded()))
    }
}
