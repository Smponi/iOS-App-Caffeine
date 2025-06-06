import SwiftUI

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