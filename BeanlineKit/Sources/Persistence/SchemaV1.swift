import Foundation
import SwiftData

/// The schema the app shipped with as "CaffeineTracker" (unversioned).
///
/// ⚠️ Frozen. These declarations must stay byte-for-byte equivalent to the models of
/// `master @ 4743ad8` – same entity names, property names, types, optionality and attributes –
/// so SwiftData recognises existing stores as version 1 and migrates them without data loss.
public enum SchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [FavoriteDrink.self, ConsumptionEntry.self, SleepRating.self, ZeroCaffeineDay.self]
    }

    @Model
    public final class FavoriteDrink {
        public var id: UUID = UUID()
        public var name: String = ""
        public var caffeineMg: Int = 0
        public var iconName: String = "cup.and.saucer"
        public var sortOrder: Int = 0
        public var createdAt: Date = Date()

        public init(name: String, caffeineMg: Int, iconName: String = "cup.and.saucer") {
            self.name = name
            self.caffeineMg = caffeineMg
            self.iconName = iconName
        }
    }

    @Model
    public final class ConsumptionEntry {
        public var id: UUID = UUID()
        public var timestamp: Date = Date()
        public var drinkName: String = ""
        public var caffeineMg: Int = 0
        public var iconName: String = "cup.and.saucer"
        public var dailyLimitAtConsumptionMg: Int

        public init(
            drinkName: String,
            caffeineMg: Int,
            iconName: String = "cup.and.saucer",
            timestamp: Date = Date(),
            dailyLimitAtConsumptionMg: Int
        ) {
            self.drinkName = drinkName
            self.caffeineMg = caffeineMg
            self.iconName = iconName
            self.timestamp = timestamp
            self.dailyLimitAtConsumptionMg = dailyLimitAtConsumptionMg
        }
    }

    @Model
    public final class SleepRating {
        @Attribute(.unique) public var dateStamp: Date
        public var quality: SleepQuality

        public init(dateStamp: Date, quality: SleepQuality) {
            self.dateStamp = dateStamp
            self.quality = quality
        }
    }

    @Model
    public final class ZeroCaffeineDay {
        @Attribute(.unique) public var dateStamp: Date

        public init(dateStamp: Date) {
            self.dateStamp = Calendar.current.startOfDay(for: dateStamp)
        }
    }
}
