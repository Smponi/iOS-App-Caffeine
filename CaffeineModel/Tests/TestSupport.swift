import Foundation

/// A fixed Gregorian calendar in Europe/Berlin, so tests are independent of the machine's
/// locale and exercise real daylight-saving transitions (last Sunday of March / October).
let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    calendar.locale = Locale(identifier: "de_DE")
    return calendar
}()

/// Builds a date in `berlin` from wall-clock components.
func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0) -> Date {
    let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second)
    return berlin.date(from: components)!
}

/// Wall-clock "HH:mm" of `date` in `berlin`.
func clock(_ date: Date) -> String {
    let parts = berlin.dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", parts.hour!, parts.minute!)
}

extension Double {
    func isClose(to other: Double, tolerance: Double = 1e-6) -> Bool {
        abs(self - other) <= tolerance
    }
}
