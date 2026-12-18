@testable import BeanlineKit
import CaffeineModel
import Foundation
import Testing

@Suite("Settings")
@MainActor
struct SettingsTests {
    private func makeDefaults() -> UserDefaults {
        let name = "BeanlineKitTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func defaultsWhenNothingIsStored() {
        let snapshot = SettingsSnapshot.current(makeDefaults())
        #expect(snapshot == SettingsSnapshot())
        #expect(snapshot.dailyLimitMg == 400)
        #expect(snapshot.halfLifeHours == 5)
        #expect(snapshot.sleepThresholdMg == 50)
        #expect(snapshot.bedtime == .default)
    }

    @Test func storeWritesThroughToDefaults() {
        let defaults = makeDefaults()
        let store = SettingsStore(defaults: defaults)
        store.dailyLimitMg = 300
        store.metabolism = .slow
        store.bedtime = Bedtime(hour: 22, minute: 30)

        let snapshot = SettingsSnapshot.current(defaults)
        #expect(snapshot.dailyLimitMg == 300)
        #expect(snapshot.halfLifeHours == 7)
        #expect(snapshot.bedtime.minutesAfterMidnight == 22 * 60 + 30)
        #expect(SettingsStore(defaults: defaults).metabolism == .slow)
    }

    @Test func invalidStoredValuesAreClamped() {
        let defaults = makeDefaults()
        defaults.set(5000, forKey: SettingsKey.dailyLimitMg)
        defaults.set(0.5, forKey: SettingsKey.halfLifeHours)
        defaults.set(-1, forKey: SettingsKey.sleepThresholdMg)
        let snapshot = SettingsSnapshot.current(defaults)
        #expect(snapshot.dailyLimitMg == 1000)
        #expect(snapshot.halfLifeHours == 3)
        #expect(snapshot.sleepThresholdMg == 10)
    }

    @Test func importsLegacySettingsOnce() {
        let legacy = makeDefaults()
        legacy.set(275, forKey: "dailyLimitMg")
        legacy.set(false, forKey: "hapticFeedbackEnabled")
        legacy.set("Dark", forKey: "colorScheme")
        legacy.set(true, forKey: "hasCompletedOnboarding")
        legacy.set(true, forKey: "remindersEnabled")
        let shared = makeDefaults()

        LegacySettingsImporter.importIfNeeded(from: legacy, into: shared)
        let store = SettingsStore(defaults: shared)
        #expect(store.dailyLimitMg == 275)
        #expect(!store.hapticsEnabled)
        #expect(store.appearance == .dark)
        #expect(store.hasCompletedOnboarding)
        #expect(store.sleepCheckReminderEnabled)

        // A second run does not overwrite newer values.
        store.dailyLimitMg = 350
        legacy.set(100, forKey: "dailyLimitMg")
        LegacySettingsImporter.importIfNeeded(from: legacy, into: shared)
        #expect(SettingsSnapshot.current(shared).dailyLimitMg == 350)
    }

    @Test("Metabolism snaps to the nearest step", arguments: [(2.0, Metabolism.fast), (4.1, .normal), (6.2, .slow), (9.0, .slow)])
    func metabolismFromHalfLife(hours: Double, expected: Metabolism) {
        #expect(Metabolism(halfLifeHours: hours) == expected)
    }
}

@Suite("Drink library")
struct DrinkLibraryTests {
    @Test func identifiersAreUniqueAndSizesValid() {
        let ids = DrinkLibrary.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        for drink in DrinkLibrary.all {
            #expect(!drink.sizes.isEmpty, "\(drink.id) has no sizes")
            #expect(drink.sizes.indices.contains(drink.defaultSizeIndex), "\(drink.id) default size out of range")
            #expect(drink.sizes.allSatisfy { $0.milligrams >= 0 })
        }
    }

    @Test func everyCategoryHasDrinks() {
        for category in DrinkCategory.allCases {
            #expect(!DrinkLibrary.drinks(in: category).isEmpty)
        }
    }

    @Test func defaultAndFallbackIDsExist() {
        for id in DrinkLibrary.defaultFavoriteIDs + DrinkLibrary.eveningFallbackIDs {
            #expect(DrinkLibrary.drink(id: id) != nil, "missing \(id)")
        }
        let evening = DrinkLibrary.eveningFallbackIDs.compactMap { DrinkLibrary.drink(id: $0) }
        #expect(evening.allSatisfy { $0.isLowCaffeine })
    }

    @Test func searchIsCaseInsensitive() {
        #expect(DrinkLibrary.search("ESPRESSO").contains { $0.id == "espresso" })
        #expect(DrinkLibrary.search("").count == DrinkLibrary.all.count)
    }

    @Test func sizeLabels() {
        let german = Locale(identifier: "de_DE")
        func plain(_ size: DrinkSize) -> String? {
            size.displayLabel(locale: german)?.replacing("\u{a0}", with: " ").replacing("\u{202f}", with: " ")
        }
        #expect(DrinkSize(label: "Doppio", milligrams: 130).displayLabel(locale: german) == "Doppio")
        #expect(plain(DrinkSize(milligrams: 50, volumeMilliliters: 300)) == "0,3 l")
        #expect(plain(DrinkSize(milligrams: 80, volumeMilliliters: 30)) == "30 ml")
        #expect(DrinkSize(milligrams: 80).displayLabel(locale: german) == nil)
    }
}
