import Foundation
import SwiftData

/// One-time work on app launch: import the pre-Beanline store and seed default favourites.
///
/// Runs off the main actor on its own `ModelContext`; `@Query` views pick up the changes when
/// the context saves.
@ModelActor
public actor StoreBootstrap {
    /// Where CaffeineTracker (V1) kept its store: SwiftData's default location inside the
    /// app's own container, invisible to the widget extension.
    public static var legacyStoreURL: URL {
        URL.applicationSupportDirectory.appending(path: "default.store", directoryHint: .notDirectory)
    }

    public struct Report: Sendable, Equatable {
        public var importedEntries = 0
        public var importedDrinks = 0
        public var importedSleepRatings = 0
        public var importedZeroDays = 0
        public var seededDefaults = false
    }

    /// Imports the legacy store (if present), then seeds the default favourites (once).
    ///
    /// - Parameter defaultsSuite: Suite of the defaults that remember whether seeding happened;
    ///   `nil` means the App Group. (`UserDefaults` itself is not `Sendable`.)
    public func run(
        legacyStoreURL: URL = StoreBootstrap.legacyStoreURL,
        defaultsSuite: String? = nil
    ) throws -> Report {
        let defaults = defaultsSuite.flatMap(UserDefaults.init(suiteName:)) ?? AppGroup.userDefaults
        var report = try importLegacyStore(at: legacyStoreURL)
        report.seededDefaults = try seedDefaultDrinksIfNeeded(defaults: defaults)
        return report
    }

    // MARK: Legacy import

    /// Opens the V1 store at its old location – migrating it to V2 in place – copies every
    /// object into the shared store (skipping ones that already exist) and deletes the old files.
    func importLegacyStore(at url: URL) throws -> Report {
        var report = Report()
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { return report }
        Log.store.info("Found a CaffeineTracker store; importing it into the App Group store.")

        let legacyContainer = try BeanlineStore.makeContainer(url: url)
        let source = ModelContext(legacyContainer)
        let target = modelContext

        let existingEntryIDs = Set(try target.fetch(FetchDescriptor<ConsumptionEntry>()).map(\.id))
        for entry in try source.fetch(FetchDescriptor<ConsumptionEntry>()) where !existingEntryIDs.contains(entry.id) {
            target.insert(ConsumptionEntry(
                id: entry.id,
                drinkName: entry.drinkName,
                caffeineMg: entry.caffeineMg,
                iconName: DrinkSymbol.migrate(entry.iconName),
                timestamp: entry.timestamp,
                dailyLimitAtConsumptionMg: entry.dailyLimitAtConsumptionMg,
                sizeLabel: entry.sizeLabel,
                sourceDrinkID: entry.sourceDrinkID,
                healthKitUUID: entry.healthKitUUID
            ))
            report.importedEntries += 1
        }

        let existingDrinkIDs = Set(try target.fetch(FetchDescriptor<DrinkDefinition>()).map(\.id))
        let existingFavoriteCount = try target.fetchCount(FetchDescriptor<DrinkDefinition>(predicate: #Predicate { $0.isFavorite }))
        for drink in try source.fetch(FetchDescriptor<DrinkDefinition>(sortBy: [SortDescriptor(\.favoriteOrder)]))
        where !existingDrinkIDs.contains(drink.id) {
            target.insert(DrinkDefinition(
                id: drink.id,
                libraryID: drink.libraryID,
                name: drink.name,
                category: drink.category,
                symbolName: drink.symbolName,
                sizes: drink.sizes,
                defaultSizeIndex: drink.defaultSizeIndex,
                isFavorite: drink.isFavorite,
                favoriteOrder: existingFavoriteCount + drink.favoriteOrder,
                isCustom: drink.isCustom,
                createdAt: drink.createdAt
            ))
            report.importedDrinks += 1
        }

        let existingNights = Set(try target.fetch(FetchDescriptor<SleepRating>()).map(\.dateStamp))
        for rating in try source.fetch(FetchDescriptor<SleepRating>()) where !existingNights.contains(rating.dateStamp) {
            let copy = SleepRating(
                dateStamp: rating.dateStamp,
                quality: rating.quality,
                durationMinutes: rating.durationMinutes,
                bedtime: rating.bedtime,
                wakeTime: rating.wakeTime
            )
            copy.sourceRaw = rating.sourceRaw
            target.insert(copy)
            report.importedSleepRatings += 1
        }

        let existingZeroDays = Set(try target.fetch(FetchDescriptor<ZeroCaffeineDay>()).map(\.dateStamp))
        for day in try source.fetch(FetchDescriptor<ZeroCaffeineDay>()) where !existingZeroDays.contains(day.dateStamp) {
            let copy = ZeroCaffeineDay(dateStamp: day.dateStamp)
            copy.dateStamp = day.dateStamp // keep the stored value exactly
            target.insert(copy)
            report.importedZeroDays += 1
        }

        try target.save()
        // Only after the copy is safely saved: remove the old store and its WAL/SHM files.
        for suffix in ["", "-wal", "-shm"] {
            let file = URL(filePath: url.path(percentEncoded: false) + suffix)
            if FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) {
                try FileManager.default.removeItem(at: file)
            }
        }
        Log.store.info("Imported \(report.importedEntries) entries, \(report.importedDrinks) drinks, \(report.importedSleepRatings) nights, \(report.importedZeroDays) caffeine-free days.")
        return report
    }

    // MARK: Seeding

    func seedDefaultDrinksIfNeeded(defaults: UserDefaults) throws -> Bool {
        guard !defaults.bool(forKey: SettingsKey.didSeedDefaultDrinks) else { return false }
        defer { defaults.set(true, forKey: SettingsKey.didSeedDefaultDrinks) }
        guard try modelContext.fetchCount(FetchDescriptor<DrinkDefinition>()) == 0 else { return false }

        for (order, id) in DrinkLibrary.defaultFavoriteIDs.enumerated() {
            guard let drink = DrinkLibrary.drink(id: id) else { continue }
            modelContext.insert(drink.makeDefinition(isFavorite: true, favoriteOrder: order))
        }
        try modelContext.save()
        Log.store.info("Seeded default favourites.")
        return true
    }
}
