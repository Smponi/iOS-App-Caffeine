import Foundation

/// A person's usual bedtime as a wall-clock time, e.g. 23:30.
///
/// Beanline's day runs from 05:00 to 05:00 (the line on "Jetzt" spans 05–01), so a bedtime
/// of 00:30 belongs to the evening before it.
public struct Bedtime: Hashable, Sendable, Codable {
    /// Hour at which a new logical day begins.
    public static let dayStartHour = 5
    public static let `default` = Bedtime(hour: 23, minute: 0)

    /// Minutes after midnight, normalised to `0..<1440`.
    public let minutesAfterMidnight: Int

    public init(minutesAfterMidnight: Int) {
        let day = 24 * 60
        self.minutesAfterMidnight = ((minutesAfterMidnight % day) + day) % day
    }

    public init(hour: Int, minute: Int) {
        self.init(minutesAfterMidnight: hour * 60 + minute)
    }

    public var hour: Int { minutesAfterMidnight / 60 }
    public var minute: Int { minutesAfterMidnight % 60 }

    /// The start (05:00) of the logical day that contains `date`.
    public static func logicalDayStart(containing date: Date, calendar: Calendar) -> Date {
        let midnight = calendar.startOfDay(for: date)
        let start = calendar.date(bySettingHour: dayStartHour, minute: 0, second: 0, of: midnight) ?? midnight
        if date >= start { return start }
        let previous = calendar.date(byAdding: .day, value: -1, to: midnight) ?? midnight
        return calendar.date(bySettingHour: dayStartHour, minute: 0, second: 0, of: previous) ?? previous
    }

    /// The bedtime that ends the logical day containing `date`.
    ///
    /// The result can lie before `date` (e.g. at 00:40 with a bedtime of 23:30): the person
    /// is past bedtime. Wall-clock arithmetic goes through `Calendar`, so 23- and 25-hour
    /// days around daylight-saving transitions are handled.
    public func date(endingDayContaining date: Date, calendar: Calendar) -> Date {
        let dayStart = Self.logicalDayStart(containing: date, calendar: calendar)
        let startMidnight = calendar.startOfDay(for: dayStart)
        let belongsToNextCalendarDay = hour < Self.dayStartHour
        let day = belongsToNextCalendarDay
            ? (calendar.date(byAdding: .day, value: 1, to: startMidnight) ?? startMidnight)
            : startMidnight
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
            ?? day.addingTimeInterval(TimeInterval(minutesAfterMidnight * 60))
    }
}
