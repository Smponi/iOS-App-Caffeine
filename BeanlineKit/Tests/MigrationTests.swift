@testable import BeanlineKit
import Foundation
import SwiftData
import Testing

/// Each test works on its own store files in a fresh temporary directory.
private func temporaryStoreURL() throws -> URL {
    let directory = FileManager.default.temporaryDirectory.appending(path: "Application Support \(UUID().uuidString)", directoryHint: .isDirectory) // space on purpose, like the real location
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory.appending(path: "Test.store")
}

/// Writes a store exactly like CaffeineTracker did: unversioned `Schema` of the V1 models,
/// no migration plan.
private func writeV1Store(at url: URL, _ populate: (ModelContext) throws -> Void) throws {
    let schema = Schema([
        SchemaV1.FavoriteDrink.self, SchemaV1.ConsumptionEntry.self,
        SchemaV1.SleepRating.self, SchemaV1.ZeroCaffeineDay.self,
    ])
    let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
    let context = ModelContext(container)
    try populate(context)
    try context.save()
}

@Suite("Schema migration", .serialized)
struct MigrationTests {
    @Test func v1StoreMigratesToV2WithoutDataLoss() throws {
        let url = try temporaryStoreURL()
        let morning = Date(timeIntervalSince1970: 1_766_041_200) // 18.12.2025 08:00 CET
        let entryID = UUID()
        let customID = UUID()

        try writeV1Store(at: url) { context in
            let entry = SchemaV1.ConsumptionEntry(drinkName: "Espresso", caffeineMg: 80, iconName: "cup.and.saucer.fill", timestamp: morning, dailyLimitAtConsumptionMg: 350)
            entry.id = entryID
            context.insert(entry)
            context.insert(SchemaV1.ConsumptionEntry(drinkName: "Cola", caffeineMg: 40, timestamp: morning.addingTimeInterval(3600), dailyLimitAtConsumptionMg: 350))

            let espresso = SchemaV1.FavoriteDrink(name: "Espresso", caffeineMg: 80, iconName: "cup.and.saucer")
            espresso.sortOrder = 1
            let custom = SchemaV1.FavoriteDrink(name: "Omas Mokka", caffeineMg: 95, iconName: "mug.fill")
            custom.id = customID
            custom.sortOrder = 0
            context.insert(espresso)
            context.insert(custom)

            context.insert(SchemaV1.SleepRating(dateStamp: Calendar.current.startOfDay(for: morning), quality: .good))
            context.insert(SchemaV1.ZeroCaffeineDay(dateStamp: morning.addingTimeInterval(-86_400)))
        }

        let container = try BeanlineStore.makeContainer(url: url)
        let context = ModelContext(container)

        let entries = try context.fetch(FetchDescriptor<ConsumptionEntry>(sortBy: [SortDescriptor(\.timestamp)]))
        #expect(entries.count == 2)
        let first = try #require(entries.first)
        #expect(first.id == entryID)
        #expect(first.drinkName == "Espresso")
        #expect(first.caffeineMg == 80)
        #expect(first.timestamp == morning)
        #expect(first.dailyLimitAtConsumptionMg == 350)
        #expect(first.iconName == "cup.and.saucer.fill") // stored values are not rewritten
        #expect(first.sizeLabel == nil && first.sourceDrinkID == nil && first.healthKitUUID == nil)

        let drinks = try context.fetch(FetchDescriptor<DrinkDefinition>(sortBy: [SortDescriptor(\.favoriteOrder)]))
        #expect(drinks.count == 2)
        #expect(drinks.allSatisfy { $0.isFavorite })
        // Order is preserved.
        #expect(drinks[0].id == customID)
        #expect(drinks[0].name == "Omas Mokka")
        #expect(drinks[0].isCustom)
        #expect(drinks[0].defaultMilligrams == 95)
        #expect(drinks[0].symbolName == "mug")
        // A V1 default favourite is linked to the library.
        #expect(drinks[1].libraryID == "espresso")
        #expect(!drinks[1].isCustom)
        #expect(drinks[1].sizes.count == 2)

        #expect(try context.fetchCount(FetchDescriptor<SchemaV2.FavoriteDrink>()) == 0)

        let ratings = try context.fetch(FetchDescriptor<SleepRating>())
        #expect(ratings.count == 1)
        #expect(ratings.first?.quality == .good)
        #expect(ratings.first?.source == .manual)
        #expect(ratings.first?.durationMinutes == nil)

        #expect(try context.fetchCount(FetchDescriptor<ZeroCaffeineDay>()) == 1)
    }

    @Test func migratedStoreOpensAgainWithoutChanges() throws {
        let url = try temporaryStoreURL()
        try writeV1Store(at: url) { context in
            context.insert(SchemaV1.FavoriteDrink(name: "Espresso", caffeineMg: 80))
        }
        _ = try BeanlineStore.makeContainer(url: url)
        let reopened = try BeanlineStore.makeContainer(url: url)
        #expect(try ModelContext(reopened).fetchCount(FetchDescriptor<DrinkDefinition>()) == 1)
    }

    @Test func freshStoreStartsEmpty() throws {
        let container = try BeanlineStore.makeContainer(url: try temporaryStoreURL())
        let context = ModelContext(container)
        #expect(try context.fetchCount(FetchDescriptor<ConsumptionEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<DrinkDefinition>()) == 0)
    }

    @Test func sleepRatingDateIsUnique() throws {
        let container = try BeanlineStore.makeContainer(url: try temporaryStoreURL())
        let context = ModelContext(container)
        let night = Calendar.current.startOfDay(for: .now)
        context.insert(SleepRating(dateStamp: night, quality: .bad))
        try context.save()
        context.insert(SleepRating(dateStamp: night, quality: .good, source: .manual))
        try context.save()
        // The unique constraint upserts: one night, latest value wins.
        let ratings = try context.fetch(FetchDescriptor<SleepRating>())
        #expect(ratings.count == 1)
        #expect(ratings.first?.quality == .good)
    }
}

@Suite("Store bootstrap", .serialized)
struct StoreBootstrapTests {
    private func makeDefaultsSuite() -> String {
        let name = "BeanlineKitTests-\(UUID().uuidString)"
        UserDefaults(suiteName: name)!.removePersistentDomain(forName: name)
        return name
    }

    @Test func importsLegacyStoreAndDeletesIt() async throws {
        let legacyURL = try temporaryStoreURL()
        try writeV1Store(at: legacyURL) { context in
            context.insert(SchemaV1.ConsumptionEntry(drinkName: "Espresso", caffeineMg: 80, dailyLimitAtConsumptionMg: 400))
            context.insert(SchemaV1.FavoriteDrink(name: "Mokka", caffeineMg: 90))
            context.insert(SchemaV1.SleepRating(dateStamp: Calendar.current.startOfDay(for: .now), quality: .medium))
        }
        let shared = try BeanlineStore.makeContainer(url: try temporaryStoreURL())
        let defaults = makeDefaultsSuite()

        let report = try await StoreBootstrap(modelContainer: shared).run(legacyStoreURL: legacyURL, defaultsSuite: defaults)

        #expect(report.importedEntries == 1)
        #expect(report.importedDrinks == 1)
        #expect(report.importedSleepRatings == 1)
        #expect(!report.seededDefaults) // the person already had favourites
        #expect(!FileManager.default.fileExists(atPath: legacyURL.path(percentEncoded: false)))

        let context = ModelContext(shared)
        #expect(try context.fetchCount(FetchDescriptor<ConsumptionEntry>()) == 1)
        #expect(try context.fetch(FetchDescriptor<DrinkDefinition>()).first?.name == "Mokka")

        // Running again is a no-op.
        let second = try await StoreBootstrap(modelContainer: shared).run(legacyStoreURL: legacyURL, defaultsSuite: defaults)
        #expect(second == StoreBootstrap.Report())
    }

    @Test func seedsDefaultFavouritesOnce() async throws {
        let shared = try BeanlineStore.makeContainer(url: try temporaryStoreURL())
        let defaults = makeDefaultsSuite()
        let missing = FileManager.default.temporaryDirectory.appending(path: "missing-\(UUID().uuidString).store")

        let report = try await StoreBootstrap(modelContainer: shared).run(legacyStoreURL: missing, defaultsSuite: defaults)
        #expect(report.seededDefaults)
        let favourites = try ModelContext(shared).fetch(FetchDescriptor<DrinkDefinition>(sortBy: [SortDescriptor(\.favoriteOrder)]))
        #expect(favourites.compactMap(\.libraryID) == DrinkLibrary.defaultFavoriteIDs)

        // Deleting all favourites later must not bring the defaults back.
        let context = ModelContext(shared)
        try context.delete(model: DrinkDefinition.self)
        try context.save()
        let again = try await StoreBootstrap(modelContainer: shared).run(legacyStoreURL: missing, defaultsSuite: defaults)
        #expect(!again.seededDefaults)
    }
}
