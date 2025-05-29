import SwiftUI
import SwiftData
import UIKit // Keep UIKit for UIImpactFeedbackGenerator and system colors via Color(UIColor.xxx)

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FavoriteDrink.sortOrder) private var favorites: [FavoriteDrink]
    @AppStorage("dailyLimitMg") private var dailyLimit: Int = 400
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    
    private var todayEntries: [ConsumptionEntry] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        return entries.filter { entry in
            entry.timestamp >= startOfDay
        }
    }
    
    @Query private var entries: [ConsumptionEntry]
    
    private var todayCaffeine: Int {
        todayEntries.reduce(0) { $0 + $1.caffeineMg }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Daily Summary
                    VStack(spacing: 4) {
                        ZStack {
                            CaffeineRingView(
                                currentValue: Double(todayCaffeine), 
                                maxValue: Double(dailyLimit),
                                lineWidth: 14,
                                ringSize: 110
                            )
                            
                            VStack {
                                Text("\(todayCaffeine) mg")
                                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                    .foregroundStyle(.primary)
                                
                                if dailyLimit > 0 {
                                    Text("von \(dailyLimit) mg")
                                        .font(.caption)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                        .foregroundStyle(.secondary)
                                } else {
                                    Text("heute")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.top, 10)
                    }
                    .padding(.top, 10)
                    
                    // Favorites Grid
                    if favorites.isEmpty {
                        ContentUnavailableView(
                            "Keine Favoriten",
                            systemImage: "heart.slash",
                            description: Text("Füge deine Lieblingsgetränke im Favoriten-Tab hinzu.")
                        )
                        .padding(.top, 40)
                    } else {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Schnellauswahl")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal)
                            
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 16) {
                                ForEach(favorites) { favorite in
                                    FavoriteButton(favorite: favorite) {
                                        addConsumption(favorite)
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    
                    Spacer(minLength: 100)
                }
            }
            .navigationTitle("Heute")
            .navigationBarTitleDisplayMode(.large)
        }
    }
    
    private func addConsumption(_ favorite: FavoriteDrink) {
        let entry = ConsumptionEntry(
            drinkName: favorite.name,
            caffeineMg: favorite.caffeineMg,
            iconName: favorite.iconName
        )
        
        modelContext.insert(entry)
        
        // Haptic feedback
        if hapticFeedbackEnabled {
            let impactFeedback = UIImpactFeedbackGenerator(style: .light)
            impactFeedback.impactOccurred()
        }
    }
}

struct FavoriteButton: View {
    let favorite: FavoriteDrink
    let action: () -> Void
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: favorite.iconName)
                    .font(.system(size: 28))
                    .foregroundStyle(.tint)
                    .frame(height: 35)
                
                Text(favorite.name)
                    .font(.caption)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
                
                Text("\(favorite.caffeineMg) mg")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 100)
            .background(Color(UIColor.secondarySystemGroupedBackground))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color(UIColor.separator), lineWidth: 0.5)
            )
            .scaleEffect(isPressed ? 0.95 : 1.0)
        }
        .buttonStyle(.plain)
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in
            withAnimation(.easeInOut(duration: 0.1)) {
                isPressed = pressing
            }
        }, perform: {})
    }
} 