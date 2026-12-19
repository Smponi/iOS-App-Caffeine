import CaffeineModel
import Foundation

// MARK: - One day, reduced to what the history and the insights compare

/// What Beanline knows about the night after a day (REDESIGN § 5.7).
public struct NightRecord: Hashable, Sendable {
    /// Felt quality (Müde · Okay · Erholt), if rated.
    public var quality: SleepQuality?
    /// Asleep time from Apple Health, if available.
    public var durationMinutes: Int?
    /// When Health saw the person fall asleep, if available.
    public var bedtime: Date?

    public init(quality: SleepQuality? = nil, durationMinutes: Int? = nil, bedtime: Date? = nil) {
        self.quality = quality
        self.durationMinutes = durationMinutes
        self.bedtime = bedtime
    }

    /// A night that felt bad – or, without a rating, was shorter than six hours.
    public var isPoor: Bool {
        if let quality { return quality == .bad }
        if let durationMinutes { return durationMinutes < 6 * 60 }
        return false
    }

    public var hasData: Bool { quality != nil || durationMinutes != nil }
}

/// One calendar day of the history: its drinks, its limit and the night that followed.
///
/// Pure value built once per render from the stored entries, so the month view, the filters,
/// the milestones and the insights all read the same facts.
public struct DayRecord: Hashable, Sendable {
    /// Up to this many milligrams a drink or a day counts as practically caffeine-free
    /// (decaf, herbal tea; the same bound as ``DrinkChoice/isLowCaffeine``).
    public static let caffeineFreeBound = 15.0

    /// Start of the calendar day.
    public var day: Date
    /// The day's intakes, oldest first.
    public var intakes: [Intake]
    /// Marked "koffeinfrei" in the history.
    public var isMarkedCaffeineFree: Bool
    /// The daily limit that applied (the highest limit stored with the day's entries).
    public var dailyLimit: Int
    /// The night that began on this day's evening.
    public var night: NightRecord?

    public init(day: Date, intakes: [Intake], isMarkedCaffeineFree: Bool = false, dailyLimit: Int, night: NightRecord? = nil) {
        self.day = day
        self.intakes = intakes.sorted { $0.date < $1.date }
        self.isMarkedCaffeineFree = isMarkedCaffeineFree
        self.dailyLimit = dailyLimit
        self.night = night
    }

    public var total: Double { intakes.reduce(0) { $0 + max(0, $1.milligrams) } }

    /// Something was logged or the day was marked caffeine-free.
    public var isTracked: Bool { !intakes.isEmpty || isMarkedCaffeineFree }

    public var isCaffeineFree: Bool { isTracked && total <= Self.caffeineFreeBound }

    public var isOverLimit: Bool { dailyLimit > 0 && total > Double(dailyLimit) }

    /// Drinks that actually carry caffeine (decaf does not move the needle).
    public var caffeinatedIntakes: [Intake] { intakes.filter { $0.milligrams > Self.caffeineFreeBound } }

    /// The last caffeinated drink of the day.
    public var lastCaffeine: Date? { caffeinatedIntakes.last?.date }

    /// Milligrams consumed at or after `cutoff` on this day.
    public func caffeine(after cutoff: Date) -> Double {
        intakes.filter { $0.date >= cutoff }.reduce(0) { $0 + max(0, $1.milligrams) }
    }

    /// A caffeinated drink at or after `cutoff`.
    public func hasLateCaffeine(cutoff: Date) -> Bool {
        caffeinatedIntakes.contains { $0.date >= cutoff }
    }
}

/// Builds and reads ``DayRecord``s.
public enum DayRecords {
    /// One stored drink: when, how much, and the limit that applied then.
    public struct Logged: Hashable, Sendable {
        public var intake: Intake
        public var dailyLimit: Int

        public init(intake: Intake, dailyLimit: Int) {
            self.intake = intake
            self.dailyLimit = dailyLimit
        }
    }

    /// Records for every tracked day and every day with a night, keyed by start of day.
    ///
    /// - Parameters:
    ///   - nights: Keyed by `SleepRating.dateStamp` (the day on whose evening the night began).
    ///   - defaultLimit: The limit for days without entries (today's setting).
    public static func build(
        logged: [Logged],
        caffeineFreeDays: Set<Date>,
        nights: [Date: NightRecord],
        defaultLimit: Int,
        calendar: Calendar = .current
    ) -> [Date: DayRecord] {
        let byDay = Dictionary(grouping: logged) { calendar.startOfDay(for: $0.intake.date) }
        let free = Set(caffeineFreeDays.map { calendar.startOfDay(for: $0) })
        let nightsByDay = Dictionary(nights.map { (calendar.startOfDay(for: $0.key), $0.value) }) { first, _ in first }
        let days = Set(byDay.keys).union(free).union(nightsByDay.keys)
        var records: [Date: DayRecord] = [:]
        for day in days {
            let items = byDay[day] ?? []
            records[day] = DayRecord(
                day: day,
                intakes: items.map(\.intake),
                isMarkedCaffeineFree: free.contains(day),
                dailyLimit: items.map(\.dailyLimit).max() ?? defaultLimit,
                night: nightsByDay[day]
            )
        }
        return records
    }

    /// When caffeine counts as "late" on `day`: eight hours before bedtime – 15:00 for the
    /// default bedtime of 23:00, earlier for early sleepers. Rounded down to the full hour, so
    /// the sentence reads "ab 15 Uhr" rather than "ab 15:30".
    public static func lateCutoff(on day: Date, bedtime: Bedtime, calendar: Calendar = .current) -> Date {
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: calendar.startOfDay(for: day)) ?? day
        let bed = bedtime.date(endingDayContaining: noon, calendar: calendar)
        let cutoff = bed.addingTimeInterval(-lateLead)
        let hour = calendar.component(.hour, from: cutoff)
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: cutoff) ?? cutoff
    }

    /// How long before bedtime caffeine counts as late.
    public static let lateLead: TimeInterval = 8 * 3600

    /// The caffeine level at the moment the person went to sleep: Health's sleep onset if
    /// known, otherwise the bedtime setting. Includes the previous day (half-lives of 5–7 h).
    public static func levelAtBedtime(
        of record: DayRecord,
        previous: DayRecord?,
        bedtime: Bedtime,
        curve: CaffeineCurve,
        calendar: Calendar = .current
    ) -> Double {
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: record.day) ?? record.day
        let sleep = record.night?.bedtime ?? bedtime.date(endingDayContaining: noon, calendar: calendar)
        return curve.level(at: sleep, intakes: (previous?.intakes ?? []) + record.intakes)
    }
}

// MARK: - Filters

/// The history's month filters (REDESIGN § 4.1: "über Limit / koffeinfrei / spät").
public enum HistoryFilter: String, CaseIterable, Identifiable, Hashable, Sendable {
    case caffeineFree
    case overLimit
    case late
    case poorSleep

    public var id: String { rawValue }

    public func matches(_ record: DayRecord?, bedtime: Bedtime, calendar: Calendar = .current) -> Bool {
        guard let record else { return false }
        switch self {
        case .caffeineFree: return record.isCaffeineFree
        case .overLimit: return record.isOverLimit
        case .late: return record.hasLateCaffeine(cutoff: DayRecords.lateCutoff(on: record.day, bedtime: bedtime, calendar: calendar))
        case .poorSleep: return record.night?.isPoor ?? false
        }
    }

    public var label: LocalizedStringResource {
        switch self {
        case .caffeineFree: LocalizedStringResource("Caffeine-free", bundle: .beanlineKit, comment: "History filter: days without caffeine")
        case .overLimit: LocalizedStringResource("Over the limit", bundle: .beanlineKit, comment: "History filter: days above the daily limit")
        case .late: LocalizedStringResource("Late caffeine", bundle: .beanlineKit, comment: "History filter: days with caffeine in the 8 hours before bedtime")
        case .poorSleep: LocalizedStringResource("Poor sleep", bundle: .beanlineKit, comment: "History filter: days followed by a bad night")
        }
    }
}

// MARK: - Month

/// The month calendar of the history (REDESIGN § 5.3: "Monat = Kalender, jeder Tag eine
/// Mini-Linie") and what it says about the month.
public enum MonthCalendar {
    /// Start of the month containing `date`.
    public static func start(ofMonthContaining date: Date, calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    /// Month starts from the month of `first` up to and including the month of `last`.
    public static func months(from first: Date, through last: Date, calendar: Calendar = .current) -> [Date] {
        let end = start(ofMonthContaining: last, calendar: calendar)
        var cursor = start(ofMonthContaining: min(first, last), calendar: calendar)
        var months: [Date] = []
        while cursor <= end {
            months.append(cursor)
            guard let next = calendar.date(byAdding: .month, value: 1, to: cursor) else { break }
            cursor = next
        }
        return months
    }

    /// Weeks of the month as rows of seven slots in the calendar's week order; slots outside
    /// the month are `nil`.
    public static func weeks(ofMonthContaining date: Date, calendar: Calendar = .current) -> [[Date?]] {
        let first = start(ofMonthContaining: date, calendar: calendar)
        guard let range = calendar.range(of: .day, in: .month, for: first) else { return [] }
        let weekday = calendar.component(.weekday, from: first)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        var slots: [Date?] = Array(repeating: nil, count: leading)
        for offset in 0..<range.count {
            slots.append(calendar.date(byAdding: .day, value: offset, to: first))
        }
        while slots.count % 7 != 0 { slots.append(nil) }
        return stride(from: 0, to: slots.count, by: 7).map { Array(slots[$0..<$0 + 7]) }
    }

    /// Facts about one month, counted over the days up to `today`.
    public struct Summary: Hashable, Sendable {
        public var trackedDays: Int
        /// Average milligrams per tracked day.
        public var averageMg: Int
        public var caffeineFreeDays: Int
        public var overLimitDays: Int
        public var nights: Int
        public var poorNights: Int
    }

    public static func summary(of records: [Date: DayRecord], monthContaining date: Date, today: Date, calendar: Calendar = .current) -> Summary {
        let first = start(ofMonthContaining: date, calendar: calendar)
        let next = calendar.date(byAdding: .month, value: 1, to: first) ?? first
        let end = min(next, calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today)) ?? next)
        let days = records.values.filter { $0.day >= first && $0.day < end }
        let tracked = days.filter(\.isTracked)
        let total = tracked.reduce(0) { $0 + $1.total }
        let nights = days.compactMap(\.night).filter(\.hasData)
        return Summary(
            trackedDays: tracked.count,
            averageMg: tracked.isEmpty ? 0 : Int((total / Double(tracked.count)).rounded()),
            caffeineFreeDays: tracked.filter(\.isCaffeineFree).count,
            overLimitDays: tracked.filter(\.isOverLimit).count,
            nights: nights.count,
            poorNights: nights.filter(\.isPoor).count
        )
    }
}

// MARK: - Streak and milestones

/// Calm milestones next to the streak (REDESIGN § 4.1): reached once, never lost, no badges.
public enum Milestone: Hashable, Sendable {
    /// So many days tracked in total (not necessarily in a row).
    case trackedDays(Int)
    case firstCaffeineFreeDay
    /// Seven caffeine-free days in a row.
    case caffeineFreeWeek
    /// Two weeks of nights with sleep data – enough for the first insights.
    case twoWeeksOfSleep

    public static let trackedDayThresholds = [7, 30, 100, 365]

    public struct Reached: Hashable, Sendable {
        public var milestone: Milestone
        /// The day it was reached.
        public var day: Date
    }

    /// Every milestone reached so far, oldest first.
    public static func reached(in records: [Date: DayRecord], calendar: Calendar = .current) -> [Reached] {
        let days = records.values.sorted { $0.day < $1.day }
        var result: [Reached] = []

        let tracked = days.filter(\.isTracked)
        for threshold in trackedDayThresholds where tracked.count >= threshold {
            result.append(Reached(milestone: .trackedDays(threshold), day: tracked[threshold - 1].day))
        }

        if let first = tracked.first(where: \.isCaffeineFree) {
            result.append(Reached(milestone: .firstCaffeineFreeDay, day: first.day))
        }

        var run = 0
        var previous: Date?
        for record in tracked {
            let follows = previous.flatMap { calendar.date(byAdding: .day, value: 1, to: $0) } == record.day
            run = record.isCaffeineFree ? (follows ? run + 1 : 1) : 0
            previous = record.day
            if run == 7 {
                result.append(Reached(milestone: .caffeineFreeWeek, day: record.day))
                break
            }
        }

        let nights = days.filter { $0.night?.hasData ?? false }
        if nights.count >= Insights.minimumNights {
            result.append(Reached(milestone: .twoWeeksOfSleep, day: nights[Insights.minimumNights - 1].day))
        }
        return result.sorted { $0.day < $1.day }
    }

    /// The next tracked-days milestone and how many tracked days are still missing.
    public static func next(in records: [Date: DayRecord]) -> (milestone: Milestone, remaining: Int)? {
        let count = records.values.filter(\.isTracked).count
        guard let threshold = trackedDayThresholds.first(where: { $0 > count }) else { return nil }
        return (.trackedDays(threshold), threshold - count)
    }

    /// The longest run of tracked days so far.
    public static func longestStreak(in records: [Date: DayRecord], calendar: Calendar = .current) -> Int {
        let tracked = records.values.filter(\.isTracked).map(\.day).sorted()
        var longest = 0
        var run = 0
        var previous: Date?
        for day in tracked {
            let follows = previous.flatMap { calendar.date(byAdding: .day, value: 1, to: $0) } == day
            run = follows ? run + 1 : 1
            longest = max(longest, run)
            previous = day
        }
        return longest
    }

    public var title: String {
        switch self {
        case .trackedDays(let count):
            String(localized: "\(count) days tracked", bundle: .beanlineKit, comment: "Milestone: number of days with entries in total")
        case .firstCaffeineFreeDay:
            String(localized: "First caffeine-free day", bundle: .beanlineKit, comment: "Milestone")
        case .caffeineFreeWeek:
            String(localized: "A week without caffeine", bundle: .beanlineKit, comment: "Milestone: seven caffeine-free days in a row")
        case .twoWeeksOfSleep:
            String(localized: "Two weeks of sleep", bundle: .beanlineKit, comment: "Milestone: 14 nights with sleep data; insights start")
        }
    }
}
