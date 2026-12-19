import Foundation

/// One caffeinated drink at a point in time, reduced to what the pharmacokinetic model needs.
///
/// `Intake` is deliberately independent of persistence: the app, widgets, intents and the
/// Live Activity map their stored entries to `Intake` values and hand them to ``CaffeineCurve``.
public struct Intake: Hashable, Sendable, Codable {
    /// The moment the drink was consumed.
    public var date: Date
    /// Caffeine content in milligrams. Negative values are treated as zero.
    public var milligrams: Double

    public init(date: Date, milligrams: Double) {
        self.date = date
        self.milligrams = milligrams
    }

    public init(date: Date, milligrams: Int) {
        self.init(date: date, milligrams: Double(milligrams))
    }
}
