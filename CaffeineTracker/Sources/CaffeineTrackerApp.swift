// CaffeineTrackerApp.swift

import SwiftUI
import SwiftData

@main
struct CaffeineTrackerApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            FavoriteDrink.self,
            ConsumptionEntry.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            let container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            
            // Add default favorites on first launch
            let context = container.mainContext
            let descriptor = FetchDescriptor<FavoriteDrink>()
            let existingFavorites = try context.fetch(descriptor)
            
            if existingFavorites.isEmpty {
                // Add default drinks
                let defaultDrinks = [
                    FavoriteDrink(name: "Espresso", caffeineMg: 80, iconName: "cup.and.saucer"),
                    FavoriteDrink(name: "Filterkaffee", caffeineMg: 120, iconName: "cup.and.saucer.fill"),
                    FavoriteDrink(name: "Cappuccino", caffeineMg: 80, iconName: "cup.and.saucer"),
                    FavoriteDrink(name: "Schwarztee", caffeineMg: 50, iconName: "leaf.fill"),
                    // FavoriteDrink(name: "Cola", caffeineMg: 40, iconName: "wineglass.fill"),
                    FavoriteDrink(name: "Energy Drink", caffeineMg: 80, iconName: "bolt.fill")
                ]
                
                for (index, drink) in defaultDrinks.enumerated() {
                    drink.sortOrder = index
                    context.insert(drink)
                }
                
                try context.save()
            }
            
            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            NavigationStack {
                HomeView()
            }
            .tabItem {
                Label("Home", systemImage: "house.fill")
            }

            NavigationStack {
                LogView()
            }
            .tabItem {
                Label("Protokoll", systemImage: "list.bullet")
            }

            NavigationStack {
                FavoritesView()
            }
            .tabItem {
                Label("Favoriten", systemImage: "heart.fill")
            }

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("Einstellungen", systemImage: "gearshape.fill")
            }
        }
    }
}
