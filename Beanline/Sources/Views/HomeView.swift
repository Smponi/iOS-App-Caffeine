import BeanlineKit
import SwiftUI
import SwiftData
import Charts

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<DrinkDefinition> { $0.isFavorite }, sort: \DrinkDefinition.favoriteOrder) private var favorites: [DrinkDefinition]
    @AppStorage("dailyLimitMg", store: AppGroup.userDefaults) private var dailyLimit: Int = 400
    @AppStorage("hapticFeedbackEnabled", store: AppGroup.userDefaults) private var hapticFeedbackEnabled: Bool = true
    @AppStorage("hasCompletedOnboarding", store: AppGroup.userDefaults) private var hasCompletedOnboarding: Bool = false
    @State private var showUndoNotification = false
    @State private var lastAddedEntry: ConsumptionEntry?
    @State private var notificationMessage = ""
    @State private var showSleepRatingSheet = false
    @State private var showOnboardingSheet = false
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
            VStack(spacing: 20) {
                // Daily Summary
                VStack(spacing: 4) {
                    DailyCaffeineDonutView(
                        todayEntries: todayEntries,
                        dailyLimit: dailyLimit
                    )
                    .padding(.top)
                }
                
                ScrollView {
                    VStack(spacing: 20) {
                        // Sleep Rating Button
                        if !hasRatedSleepForYesterday && isMorning() {
                            Button {
                                showSleepRatingSheet = true
                            } label: {
                                HStack {
                                    Image(systemName: "powersleep")
                                        .font(.headline)
                                    Text("home.sleep.rate.button")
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
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                        
                        // Favorites Grid
                        if favorites.isEmpty {
                            ContentUnavailableView(
                                "home.favorites.none.title",
                                systemImage: "heart.slash",
                                description: Text("home.favorites.none.description")
                            )
                            .padding(.top, 40)
                        } else {
                            VStack(alignment: .leading, spacing: 16) {
                                Text("home.favorites.quick_selection")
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
                        
                        // Today's entries list
                        if !todayEntries.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("donut.consumed_today")
                                    .font(.headline)
                                    .padding(.bottom, 4)
                                    .padding(.horizontal)
                                
                                VStack(alignment: .leading, spacing: 8) {
                                    ForEach(todayEntries.sorted(by: { $0.timestamp > $1.timestamp })) { entry in
                                        HStack {
                                            Image(systemName: entry.iconName)
                                                .foregroundColor(.secondary)
                                            Text("\(entry.drinkName) (\(entry.caffeineMg) mg)")
                                                .font(.footnote)
                                            Spacer()
                                            Text(entry.timestamp, style: .time)
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        }
                                        .padding(.vertical, 2)
                                        Divider()
                                    }
                                }
                                .padding(.horizontal)
                            }
                            .animation(.default, value: todayEntries)
                        }
                        
                        Spacer(minLength: 100)
                    }
                }
            }
            .navigationTitle("home.title")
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
                .presentationDetents([.height(250), .medium] as Set<PresentationDetent>)
                .presentationDragIndicator(.visible)
            }
            .onAppear {
                AppLogger.info(category: AppLogger.viewCycle, "HomeView appeared.")
                if !hasCompletedOnboarding {
                    showOnboardingSheet = true
                    AppLogger.info(category: AppLogger.onboarding, "Onboarding required, presenting sheet.")
                }
            }
            .sheet(isPresented: $showOnboardingSheet) {
                OnboardingView(isPresented: $showOnboardingSheet)
                    .interactiveDismissDisabled()
            }
        }
    }
    
    private func addConsumption(_ favorite: DrinkDefinition) {
        AppLogger.info(category: AppLogger.home, "Adding consumption from favorite: '\(favorite.displayName)' (\(favorite.defaultMilligrams)mg)")
        let entry = ConsumptionEntry(
            drinkName: favorite.displayName,
            caffeineMg: favorite.defaultMilligrams,
            iconName: favorite.symbolName,
            dailyLimitAtConsumptionMg: dailyLimit
        )
        
        HapticManager.shared.notify(.success)
        modelContext.insert(entry)
        lastAddedEntry = entry
        notificationMessage = String(format: NSLocalizedString("home.undo.added", comment: ""), favorite.displayName)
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
            AppLogger.info(category: AppLogger.home, "Undoing last consumption entry: '\(entryToRemove.drinkName)'")
            modelContext.delete(entryToRemove)
            lastAddedEntry = nil
            showUndoNotification = false
            HapticManager.shared.notify(.warning)
        }
    }

    private func rateSleep(quality: SleepQuality, date: Date) {
        AppLogger.info(category: AppLogger.home, "Rating sleep for date \(date) with quality '\(quality.description)'")
        let newRating = SleepRating(dateStamp: date, quality: quality)
        modelContext.insert(newRating)
        // Optionally, trigger haptic feedback
        HapticManager.shared.play(.soft)
    }

    private func isMorning() -> Bool {
        let hour = Calendar.current.component(.hour, from: Date())
        return hour >= 5 && hour < 14 // Define "morning/day" as 5 AM to 2 PM for rating previous night
    }
}

struct FavoriteButton: View {
    let favorite: DrinkDefinition
    let action: () -> Void
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: favorite.symbolName)
                    .font(.system(size: 28))
                    .foregroundStyle(.tint)
                    .frame(height: 35)
                
                Text(favorite.displayName)
                    .font(.caption)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
                
                Text("\(favorite.defaultMilligrams) mg")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 100)
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(12)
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
                    Text("common.undo")
                        .foregroundColor(.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue.opacity(0.15))
                        .cornerRadius(8)
                }
            }
            .padding()
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .onAppear {
                // This could be used for auto-dismissal if not handled by the parent view
            }
            .padding(.horizontal)
        }
    }
} 
