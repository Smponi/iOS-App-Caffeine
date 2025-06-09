// CaffeineTrackerApp.swift

import SwiftUI
import SwiftData
import UserNotifications

#if canImport(UIKit)
import UIKit
#endif

@main
struct CaffeineTrackerApp: App {
   

    @StateObject private var colorSchemeManager = ColorSchemeManager()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            FavoriteDrink.self,
            ConsumptionEntry.self,
            SleepRating.self,
            ZeroCaffeineDay.self
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            let container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            
            // Add default favorites on first launch
            let context = container.mainContext
            let descriptor = FetchDescriptor<FavoriteDrink>()
            let existingFavorites = try context.fetch(descriptor)
            
            if existingFavorites.isEmpty {
                AppLogger.info(category: AppLogger.database, "No existing favorites found. Seeding default favorites.")
                // Add default drinks
                let defaultDrinks = [
                    FavoriteDrink(name: NSLocalizedString("default.espresso", comment: ""), caffeineMg: 80, iconName: "cup.and.saucer"),
                    FavoriteDrink(name: NSLocalizedString("default.filter_coffee", comment: ""), caffeineMg: 120, iconName: "cup.and.saucer.fill"),
                    FavoriteDrink(name: NSLocalizedString("default.cappuccino", comment: ""), caffeineMg: 80, iconName: "cup.and.saucer"),
                    FavoriteDrink(name: NSLocalizedString("default.black_tea", comment: ""), caffeineMg: 50, iconName: "leaf.fill"),
                    // FavoriteDrink(name: "Cola", caffeineMg: 40, iconName: "wineglass.fill"),
                    FavoriteDrink(name: NSLocalizedString("default.energy_drink", comment: ""), caffeineMg: 80, iconName: "bolt.fill")
                ]
                
                for (index, drink) in defaultDrinks.enumerated() {
                    drink.sortOrder = index
                    context.insert(drink)
                }
                
                try context.save()
                AppLogger.info(category: AppLogger.database, "Default favorites seeded successfully.")
            }
            
            return container
        } catch {
            AppLogger.fault(category: AppLogger.database, "Could not create ModelContainer: \(error.localizedDescription)")
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(colorSchemeManager)
                .preferredColorScheme(colorSchemeManager.colorSchemeOption.colorScheme)
        }
        .modelContainer(sharedModelContainer)
    }
}

#if os(iOS)
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        return true
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        return .portrait
    }
}
#endif
