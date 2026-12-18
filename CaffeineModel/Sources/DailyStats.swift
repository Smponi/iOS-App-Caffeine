import Foundation

/// Calendar-day statistics: daily totals and the tracking streak.
///
/// Days are calendar days in the given `Calendar` (midnight to midnight), the same unit the
/// history and the daily limit use. Day arithmetic goes through `Calendar`, so 23- and 25-hour
/// days around daylight-saving transitions count as one day each.
public enum DailyStats {
    /// Sum of milligrams consumed on the calendar day containing `day`.
    public static func total(of intakes: some Sequence<Intake>, onDayContaining day: Date, calendar: Calendar) -> Double {
        let interval = dayInterval(containing: day, calendar: calendar)
        return intakes.reduce(0) { sum, intake in
            interval.contains(intake.date) ? sum + max(0, intake.milligrams) : sum
        }
    }

    /// Totals per calendar day, keyed by the start of the day.
    public static func totalsByDay(of intakes: some Sequence<Intake>, calendar: Calendar) -> [Date: Double] {
        var totals: [Date: Double] = [:]
        for intake in intakes {
            totals[calendar.startOfDay(for: intake.date), default: 0] += max(0, intake.milligrams)
        }
        return totals
    }

    /// The half-open interval `[start of day, start of next day)` containing `date`.
    public static func dayInterval(containing date: Date, calendar: Calendar) -> Range<Date> {
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return start..<end
    }

    /// Number of consecutive tracked days ending today.
    ///
    /// A day counts as tracked if it has at least one entry or was marked caffeine-free.
    /// Today is optional: an untracked today does not break a streak that ran until yesterday
    /// (the day is not over yet), it just does not add to it.
    ///
    /// - Parameter trackedDays: Any dates on tracked days; they are normalised to the start of day.
    public static func streak(trackedDays: some Sequence<Date>, today: Date, calendar: Calendar) -> Int {
        let days = Set(trackedDays.map { calendar.startOfDay(for: $0) })
        var cursor = calendar.startOfDay(for: today)
        if !days.contains(cursor) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = yesterday
        }
        var count = 0
        while days.contains(cursor) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return count
    }
}
