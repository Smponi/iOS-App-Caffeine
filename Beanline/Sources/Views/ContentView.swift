import BeanlineKit
import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            HomeView()
            .tabItem {
                Label("tab.home", systemImage: "house.fill")
            }

            LogView()
            .tabItem {
                Label("tab.log", systemImage: "list.bullet")
            }

            FavoritesView()
            .tabItem {
                Label("tab.favorites", systemImage: "heart.fill")
            }

            SettingsView()
            .tabItem {
                Label("tab.settings", systemImage: "gearshape.fill")
            }
        }
    }
} 