// CaffeineTrackerApp.swift

import SwiftUI
import SwiftData
import UserNotifications

@main
struct CaffeineTrackerApp: App {
    @StateObject private var appState = AppState()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            FavoriteDrink.self,
            ConsumptionEntry.self,
            SleepRating.self,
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
            }
            
            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    init() {
        requestNotificationPermission()
        scheduleDailySleepRatingNotification()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
        }
        .modelContainer(sharedModelContainer)
    }

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            if granted {
                print("Notification permission granted.")
            } else if let error = error {
                print("Notification permission error: \(error.localizedDescription)")
            }
        }
    }

    func scheduleDailySleepRatingNotification() {
        let center = UNUserNotificationCenter.current()

        // Check if notification is already scheduled to avoid duplicates
        center.getPendingNotificationRequests { requests in
            if requests.contains(where: { $0.identifier == "dailySleepRatingReminder" }) {
                print("Daily sleep rating notification already scheduled.")
                return
            }

            let content = UNMutableNotificationContent()
            content.title = NSLocalizedString("notification.sleep.title", comment: "Sleep rating notification title")
            content.body = NSLocalizedString("notification.sleep.body", comment: "Sleep rating notification body")
            content.sound = .default

            var dateComponents = DateComponents()
            dateComponents.hour = 9 // 9 AM
            dateComponents.minute = 0
            // For a repeating notification
            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)

            let request = UNNotificationRequest(identifier: "dailySleepRatingReminder", content: content, trigger: trigger)

            center.add(request) { error in
                if let error = error {
                    print("Error scheduling notification: \(error.localizedDescription)")
                } else {
                    print("Daily sleep rating notification scheduled successfully for 9:00 AM.")
                }
            }
        }
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            NavigationStack {
                HomeView()
            }
            .tabItem {
                Label("tab.home", systemImage: "house.fill")
            }

            NavigationStack {
                LogView()
            }
            .tabItem {
                Label("tab.log", systemImage: "list.bullet")
            }

            NavigationStack {
                FavoritesView()
            }
            .tabItem {
                Label("tab.favorites", systemImage: "heart.fill")
            }

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("tab.settings", systemImage: "gearshape.fill")
            }
        }
    }
}

// You might have an AppState class like this, or manage state differently
class AppState: ObservableObject {
    // Your global app state properties can go here
}
