import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var showingUndoButton = false
    @State private var lastAddedEntry: ConsumptionEntry?

    // Fetch today's consumption entries
    @Query(sort: [SortDescriptor<ConsumptionEntry>(\.timestamp, order: .reverse)])
    private var consumptionEntries: [ConsumptionEntry]

    // Fetch favorite drinks, sorted by user-defined order
    @Query(sort: [SortDescriptor<FavoriteDrink>(\.order)])
    private var favoriteDrinks: [FavoriteDrink]

    // Access dailyCaffeineLimit from AppStorage
    @AppStorage(AppStorageKeys.dailyCaffeineLimit) private var dailyCaffeineLimitSetting: Int = 400
    // Access hapticFeedbackEnabled from AppStorage
    @AppStorage(AppStorageKeys.hapticFeedbackEnabled) private var hapticFeedbackEnabled: Bool = true

    private var todaysCaffeineTotal: Int {
        consumptionEntries
            .filter { Calendar.current.isDateInToday($0.timestamp) }
            .reduce(0) { $0 + $1.caffeineMg }
    }
    
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading) {
                // Daily Caffeine Summary
                HStack {
                    Text("\(todaysCaffeineTotal) mg")
                        .font(.largeTitle)
                        .fontWeight(.semibold)
                    Text("von \(dailyCaffeineLimitSetting) mg Tageslimit")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal)
                .padding(.top)

                Text("Favoriten")
                    .font(.headline)
                    .padding(.horizontal)
                    .padding(.top)

                // Favorites List
                if favoriteDrinks.isEmpty {
                    ContentUnavailableView(
                        "Keine Favoriten",
                        systemImage: "heart.slash",
                        description: Text("Füge Getränke zu deinen Favoriten hinzu, um sie hier schnell zu loggen.")
                    )
                } else {
                    List {
                        ForEach(favoriteDrinks) { drink in
                            Button(action: {
                                logDrink(drink)
                            }) {
                                HStack {
                                    Image(systemName: drink.iconName)
                                        .foregroundColor(.accentColor)
                                    VStack(alignment: .leading) {
                                        Text(drink.name)
                                            .font(.headline)
                                        Text("~\(drink.caffeineMg) mg")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .buttonStyle(.plain) // Use plain button style for list items
                        }
                    }
                    .listStyle(.plain) // Use plain list style
                }
                
                Spacer() // Pushes content to the top
            }
            .navigationTitle("Heute")
            .toolbar {
                if showingUndoButton {
                    ToolbarItem(placement: .bottomBar) {
                        Button("Rückgängig") {
                            undoLastLog()
                        }
                    }
                }
            }
        }
    }

    private func logDrink(_ drink: FavoriteDrink) {
        let newEntry = ConsumptionEntry(
            drinkName: drink.name,
            caffeineMg: drink.caffeineMg,
            iconName: drink.iconName,
            favoriteDrinkID: drink.id
        )
        modelContext.insert(newEntry)
        lastAddedEntry = newEntry // Store for potential undo
        triggerHapticFeedback()
        showUndoTemporarily()

        // TODO: Optional HealthKit integration
    }

    private func undoLastLog() {
        if let entryToUndo = lastAddedEntry {
            // Ensure the entry is still in the context before deleting
            // This check might be more complex if entries could be deleted by other means
            if let fetchedEntry = consumptionEntries.first(where: { $0.id == entryToUndo.id }) {
                 modelContext.delete(fetchedEntry)
                 lastAddedEntry = nil
                 showingUndoButton = false
                 triggerHapticFeedback(style: .heavy) // Different feedback for undo
            } else {
                // Entry might have been deleted already or context changed
                print("Could not find entry to undo in current context.")
                lastAddedEntry = nil
                showingUndoButton = false;
            }
        }
    }

    private func showUndoTemporarily() {
        showingUndoButton = true
        // Hide the undo button after a few seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            if lastAddedEntry != nil { // Only hide if no other log happened in between
                 showingUndoButton = false
            }
        }
    }

    private func triggerHapticFeedback(style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        // Check app-specific setting for haptics
        if hapticFeedbackEnabled {
            let generator = UIImpactFeedbackGenerator(style: style)
            generator.impactOccurred()
        }
    }
}

#Preview {
    // It's good practice to inject some sample data for previews
    // and also ensure the model container is set up.
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: FavoriteDrink.self, ConsumptionEntry.self, configurations: config)

    // Sample Data
    let sampleFavorite1 = FavoriteDrink(name: "Espresso", caffeineMg: 80, iconName: "cup.and.saucer.fill", order: 0)
    let sampleFavorite2 = FavoriteDrink(name: "Filterkaffee", caffeineMg: 120, iconName: "mug.fill", order: 1)
    let sampleFavorite3 = FavoriteDrink(name: "Cola", caffeineMg: 40, iconName: "takeoutbag.and.cup.and.straw.fill", order: 2)
    container.mainContext.insert(sampleFavorite1)
    container.mainContext.insert(sampleFavorite2)
    container.mainContext.insert(sampleFavorite3)
    
    let sampleEntry1 = ConsumptionEntry(drinkName: "Espresso", caffeineMg: 80, iconName: "cup.and.saucer.fill", favoriteDrinkID: sampleFavorite1.id)
    // Simulate it was logged a bit earlier today
    sampleEntry1.timestamp = Calendar.current.date(byAdding: .hour, value: -2, to: Date())!
    container.mainContext.insert(sampleEntry1)


    return NavigationStack {
        HomeView()
    }
    .modelContainer(container)
} 