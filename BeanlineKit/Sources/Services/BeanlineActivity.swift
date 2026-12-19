import ActivityKit
import CaffeineModel
import Foundation

/// The Live Activity that starts after a drink and ends in the sleep zone (REDESIGN § 6).
///
/// The content state carries the intakes and the model parameters, not precomputed numbers,
/// so the views can draw the same line as the app.
public struct BeanlineActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        /// Intakes that still matter for the curve (last 36 h).
        public var intakes: [Intake]
        /// When the state was computed; the views evaluate the curve at this moment.
        public var updatedAt: Date
        public var halfLifeHours: Double
        public var thresholdMg: Int
        public var bedtimeMinutes: Int
        public var dailyLimitMg: Int
        public var lastDrinkName: String
        public var lastDrinkTime: Date
        /// The first favourite, offered as a one-tap button.
        public var quickDrinkID: String?
        public var quickDrinkName: String?

        public init(
            intakes: [Intake],
            updatedAt: Date,
            settings: SettingsSnapshot,
            lastDrinkName: String,
            lastDrinkTime: Date,
            quickDrink: DrinkChoice?
        ) {
            self.intakes = intakes
            self.updatedAt = updatedAt
            self.halfLifeHours = settings.halfLifeHours
            self.thresholdMg = settings.sleepThresholdMg
            self.bedtimeMinutes = settings.bedtime.minutesAfterMidnight
            self.dailyLimitMg = settings.dailyLimitMg
            self.lastDrinkName = lastDrinkName
            self.lastDrinkTime = lastDrinkTime
            self.quickDrinkID = quickDrink?.id
            self.quickDrinkName = quickDrink?.name
        }

        public var settings: SettingsSnapshot {
            SettingsSnapshot(
                dailyLimitMg: dailyLimitMg,
                halfLifeHours: halfLifeHours,
                sleepThresholdMg: thresholdMg,
                bedtime: Bedtime(minutesAfterMidnight: bedtimeMinutes)
            )
        }

        /// The status as of ``updatedAt``. The morning question never applies here.
        public func status(calendar: Calendar = .current) -> NowStatus {
            NowStatus.compute(intakes: intakes, now: updatedAt, settings: settings, lastNightAnswered: true, calendar: calendar)
        }
    }

    public init() {}
}
