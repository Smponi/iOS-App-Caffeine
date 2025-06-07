import Foundation
import SwiftData

@MainActor
enum Database {
    static let modelContainer: ModelContainer = {
        let schema = Schema([
            FavoriteDrink.self,
            ConsumptionEntry.self,
            SleepRating.self,
            ZeroCaffeineDay.self
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()
    
    static func allDrinks() -> [FavoriteDrink] {
        let descriptor = FetchDescriptor<FavoriteDrink>(sortBy: [SortDescriptor<FavoriteDrink>(\.sortOrder)])
        do {
            return try modelContainer.mainContext.fetch(descriptor)
        } catch {
            print("Failed to fetch drinks: \(error)")
            return []
        }
    }

    static func caffeineForDrink(id: UUID) -> Int {
        let descriptor = FetchDescriptor<FavoriteDrink>(predicate: #Predicate<FavoriteDrink> { $0.id == id })
        do {
            guard let drink = try modelContainer.mainContext.fetch(descriptor).first else { return 0 }
            return drink.caffeineMg
        } catch {
            print("Failed to fetch drink: \(error)")
            return 0
        }
    }
    
    static func dailyLimit() -> Int {
        // This should probably be read from AppStorage, but App Intents run in a separate process.
        // For now, let's return a default value or find a way to share this setting.
        // A shared UserDefaults suite would be a good solution.
        // For now, hardcoding for simplicity.
        return 400
    }
    
    static func add(entry: ConsumptionEntry) {
        modelContainer.mainContext.insert(entry)
        do {
            try modelContainer.mainContext.save()
        } catch {
            print("Failed to save consumption entry: \(error)")
        }
    }

    static func todayTotalCaffeine() -> Int {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        
        let descriptor = FetchDescriptor<ConsumptionEntry>(predicate: #Predicate<ConsumptionEntry> { $0.timestamp >= startOfDay })
        do {
            let entries = try modelContainer.mainContext.fetch(descriptor)
            return entries.reduce(0) { $0 + $1.caffeineMg }
        } catch {
            print("Failed to fetch today's entries: \(error)")
            return 0
        }
    }
} 