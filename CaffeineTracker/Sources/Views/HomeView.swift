import SwiftUI
import SwiftData

// START OF DELETED BLOCK
// // Placeholder structs to resolve linter errors
// struct FavoriteDrink: Identifiable, Hashable {
//     var id = UUID()
//     var sortOrder: Int = 0
//     var name: String = "Placeholder Drink"
//     var caffeineMg: Int = 100
//     var iconName: String = "cup.and.saucer.fill"
// }
// 
// struct ConsumptionEntry: Identifiable, Hashable {
//     var id = UUID()
//     var timestamp: Date = Date()
//     var drinkName: String = "Placeholder Consumption"
//     var caffeineMg: Int = 100
//     var iconName: String = "cup.and.saucer.fill"
//     var dailyLimitAtConsumptionMg: Int = 400
// }
// 
// struct SleepRating: Identifiable, Hashable {
//     var id = UUID()
//     var dateStamp: Date = Date()
//     var quality: SleepQuality = .okay
// }
// 
// enum SleepQuality: String, CaseIterable, Identifiable {
//     case veryPoor = "Sehr Schlecht"
//     case poor = "Schlecht"
//     case okay = "Okay"
//     case good = "Gut"
//     case veryGood = "Sehr Gut"
// 
//     var id: String { self.rawValue }
// 
//     var icon: String {
//         switch self {
//         case .veryPoor: return "face.smiling.inverse" // Example icons
//         case .poor: return "smiley.fill"
//         case .okay: return "face.smiling"
//         case .good: return "face.smiling.inverse"
//         case .veryGood: return "star.fill" // Placeholder, adjust as needed
//         }
//     }
// }
// // End of placeholder structs
// END OF DELETED BLOCK

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FavoriteDrink.sortOrder) private var favorites: [FavoriteDrink]
    @AppStorage("dailyLimitMg") private var dailyLimit: Int = 400
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    @State private var showUndoNotification = false
    @State private var lastAddedEntry: ConsumptionEntry?
    @State private var notificationMessage = ""
    @State private var showSleepRatingSheet = false
    @Query(sort: \SleepRating.dateStamp, order: .reverse) private var sleepRatings: [SleepRating]
    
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
    
    private var yesterdayStartOfDay: Date {
        Calendar.current.startOfDay(for: Calendar.current.date(byAdding: .day, value: -1, to: Date())!)
    }

    private var hasRatedSleepForYesterday: Bool {
        sleepRatings.contains { Calendar.current.isDate($0.dateStamp, inSameDayAs: yesterdayStartOfDay) }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Daily Summary
                    VStack(spacing: 4) {
                        // Placeholder for new caffeine display
                        // Text("Koffein heute: \(todayCaffeine) mg / \(dailyLimit) mg") // Simple text display for now
                        //    .font(.title2)
                        //    .padding(.top)
                        CaffeineChartView(entries: todayEntries, dailyLimitMg: Double(dailyLimit))
                            .padding(.horizontal)

                    }
                    
                    // Spacer() // Removed to allow chart to take available space, adjust if needed

                    // Sleep Rating Button
                    if !hasRatedSleepForYesterday && isMorning() {
                        Button {
                            showSleepRatingSheet = true
                        } label: {
                            HStack {
                                Image(systemName: "powersleep")
                                    .font(.headline)
                                Text("Schlaf der letzten Nacht bewerten")
                                    .font(.headline)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                            }
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color(.systemGray6))
                            .cornerRadius(10)
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 20)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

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
            .overlay(
                VStack {
                    Spacer()
                    UndoNotificationView(
                        message: notificationMessage,
                        undoAction: undoLastEntry,
                        isVisible: $showUndoNotification
                    )
                    .padding(.bottom, 10)
                }
                .animation(.spring(), value: showUndoNotification)
            )
            .sheet(isPresented: $showSleepRatingSheet) {
                SleepRatingSheetView(dateToRate: yesterdayStartOfDay) { quality in
                    rateSleep(quality: quality, date: yesterdayStartOfDay)
                    showSleepRatingSheet = false
                }
                .presentationDetents([.height(250), .medium]) // Adjust height as needed
                .presentationDragIndicator(.visible)
            }
        }
    }
    
    private func addConsumption(_ favorite: FavoriteDrink) {
        let entry = ConsumptionEntry(
            drinkName: favorite.name,
            caffeineMg: favorite.caffeineMg,
            iconName: favorite.iconName,
            dailyLimitAtConsumptionMg: dailyLimit
        )
        
        modelContext.insert(entry)
        lastAddedEntry = entry
        notificationMessage = favorite.name + " hinzugefügt"
        showUndoNotification = true
        
        // Dismiss notification after a few seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if entry == lastAddedEntry { // Only hide if it's still the same undoable action
                showUndoNotification = false
            }
        }
    }

    private func undoLastEntry() {
        if let entryToRemove = lastAddedEntry {
            modelContext.delete(entryToRemove)
            lastAddedEntry = nil
            showUndoNotification = false
        }
    }

    private func rateSleep(quality: SleepQuality, date: Date) {
        let newRating = SleepRating(dateStamp: date, quality: quality)
        modelContext.insert(newRating)
        // Optionally, trigger haptic feedback
        if hapticFeedbackEnabled {
            #if canImport(UIKit)
            // On iOS, use UIKit haptics
            let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
            impactFeedback.impactOccurred()
            #elseif canImport(AppKit)
            // On macOS, potentially use NSFeedbackPerformer if a subtle haptic is desired
            // For now, let's skip macOS haptics for this specific action or use a simple print statement
            // print("Haptic feedback (macOS placeholder)")
            #endif
        }
    }

    private func isMorning() -> Bool {
        let hour = Calendar.current.component(.hour, from: Date())
        return hour >= 5 && hour < 14 // Define "morning/day" as 5 AM to 2 PM for rating previous night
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
            .background(Color(white: 0.95))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.gray.opacity(0.5), lineWidth: 0.5)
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

struct UndoNotificationView: View {
    let message: String
    let undoAction: () -> Void
    @Binding var isVisible: Bool

    var body: some View {
        if isVisible {
            HStack {
                Text(message)
                    .foregroundColor(.primary)

                Spacer()

                Button {
                    undoAction()
                } label: {
                    Text("Rückgängig")
                        .foregroundColor(.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue.opacity(0.15))
                        .cornerRadius(8)
                }
            }
            .padding()
            .background(Color(white: 0.95))
            .cornerRadius(12)
            .shadow(color: Color.black.opacity(0.1), radius: 5, x: 0, y: 2)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .onAppear {
                // This could be used for auto-dismissal if not handled by the parent view
            }
            .padding(.horizontal)
        }
    }
} 
