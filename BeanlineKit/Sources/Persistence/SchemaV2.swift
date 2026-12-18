import Foundation
import SwiftData

/// Beanline 1.0 (REDESIGN § 9).
///
/// Changes from V1:
/// - `ConsumptionEntry`: `sizeLabel`, `sourceDrinkID`, `healthKitUUID`; index on `timestamp`.
/// - `DrinkDefinition`: new; replaces `FavoriteDrink` (category, sizes, favourite order).
/// - `SleepRating`: `quality` becomes optional; `durationMinutes`, `bedtime`, `wakeTime`, `source`.
/// - `FavoriteDrink` stays only so the V1 → V2 stage can convert its rows; it is empty afterwards.
public enum SchemaV2: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [FavoriteDrink.self, DrinkDefinition.self, ConsumptionEntry.self, SleepRating.self, ZeroCaffeineDay.self]
    }

    /// Legacy V1 favourite. Read once by the migration, never written. Do not use.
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

    /// A drink the person uses: a favourite from the library or a custom drink.
    ///
    /// The built-in library itself lives in code (``DrinkLibrary``); only drinks that are
    /// favourites or custom are stored.
    @Model
    public final class DrinkDefinition {
        public var id: UUID = UUID()
        /// Stable key of the library drink this was created from; `nil` for custom drinks.
        public var libraryID: String?
        public var name: String = ""
        public var categoryRaw: String = DrinkCategory.coffee.rawValue
        public var symbolName: String = "cup.and.saucer"
        public var sizes: [DrinkSize] = []
        public var defaultSizeIndex: Int = 0
        public var isFavorite: Bool = false
        public var favoriteOrder: Int = 0
        public var isCustom: Bool = true
        public var createdAt: Date = Date()

        public init(
            id: UUID = UUID(),
            libraryID: String? = nil,
            name: String,
            category: DrinkCategory,
            symbolName: String,
            sizes: [DrinkSize],
            defaultSizeIndex: Int = 0,
            isFavorite: Bool = false,
            favoriteOrder: Int = 0,
            isCustom: Bool = true,
            createdAt: Date = Date()
        ) {
            self.id = id
            self.libraryID = libraryID
            self.name = name
            self.categoryRaw = category.rawValue
            self.symbolName = symbolName
            self.sizes = sizes
            self.defaultSizeIndex = defaultSizeIndex
            self.isFavorite = isFavorite
            self.favoriteOrder = favoriteOrder
            self.isCustom = isCustom
            self.createdAt = createdAt
        }
    }

    @Model
    public final class ConsumptionEntry {
        #Index<ConsumptionEntry>([\.timestamp])

        public var id: UUID = UUID()
        public var timestamp: Date = Date()
        public var drinkName: String = ""
        public var caffeineMg: Int = 0
        public var iconName: String = "cup.and.saucer"
        /// The daily limit at the moment of consumption, so past days are judged by the limit
        /// that applied then.
        public var dailyLimitAtConsumptionMg: Int
        /// Size chosen when logging, e.g. "Doppio" or "0,3 l".
        public var sizeLabel: String?
        /// The `DrinkDefinition.id` or library drink this entry was logged from.
        public var sourceDrinkID: UUID?
        /// UUID of the `HKQuantitySample` written for this entry, if Health writing is on.
        public var healthKitUUID: UUID?

        public init(
            id: UUID = UUID(),
            drinkName: String,
            caffeineMg: Int,
            iconName: String = "cup.and.saucer",
            timestamp: Date = Date(),
            dailyLimitAtConsumptionMg: Int,
            sizeLabel: String? = nil,
            sourceDrinkID: UUID? = nil,
            healthKitUUID: UUID? = nil
        ) {
            self.id = id
            self.drinkName = drinkName
            self.caffeineMg = caffeineMg
            self.iconName = iconName
            self.timestamp = timestamp
            self.dailyLimitAtConsumptionMg = dailyLimitAtConsumptionMg
            self.sizeLabel = sizeLabel
            self.sourceDrinkID = sourceDrinkID
            self.healthKitUUID = healthKitUUID
        }
    }

    /// One night, keyed by the start of the day on whose evening the night began.
    @Model
    public final class SleepRating {
        @Attribute(.unique) public var dateStamp: Date
        /// Felt quality (Müde · Okay · Erholt); `nil` if only Health data exists.
        public var quality: SleepQuality?
        public var durationMinutes: Int?
        public var bedtime: Date?
        public var wakeTime: Date?
        /// Raw value of ``SleepSource``; `nil` for ratings migrated from V1 (manual).
        public var sourceRaw: Int?

        public init(
            dateStamp: Date,
            quality: SleepQuality? = nil,
            durationMinutes: Int? = nil,
            bedtime: Date? = nil,
            wakeTime: Date? = nil,
            source: SleepSource = .manual
        ) {
            self.dateStamp = dateStamp
            self.quality = quality
            self.durationMinutes = durationMinutes
            self.bedtime = bedtime
            self.wakeTime = wakeTime
            self.sourceRaw = source.rawValue
        }
    }

    @Model
    public final class ZeroCaffeineDay {
        @Attribute(.unique) public var dateStamp: Date

        public init(dateStamp: Date, calendar: Calendar = .current) {
            self.dateStamp = calendar.startOfDay(for: dateStamp)
        }
    }
}
