import SwiftUI
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

struct FavoritesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor<FavoriteDrink>(\.order)])
    private var favoriteDrinks: [FavoriteDrink]
    
    @State private var showingAddFavoriteSheet = false
    @State private var editingFavorite: FavoriteDrink? = nil

    var body: some View {
        NavigationStack {
            Group {
                if favoriteDrinks.isEmpty {
                    ContentUnavailableView {
                        Label("Keine Favoriten", systemImage: "heart.slash")
                    } description: {
                        Text("Füge deine Lieblingsgetränke hinzu, um sie schnell auf dem Home-Bildschirm zu loggen.")
                    } actions: {
                        Button("Ersten Favoriten hinzufügen") {
                            showingAddFavoriteSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        ForEach(favoriteDrinks) { drink in
                            HStack {
                                Image(systemName: drink.iconName)
                                    .foregroundColor(.accentColor)
                                    .font(.title2)
                                    .frame(width: 40) // Consistent icon width
                                VStack(alignment: .leading) {
                                    Text(drink.name)
                                        .font(.headline)
                                    Text("\(drink.caffeineMg) mg Koffein")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                // Disclosure indicator or edit button could go here
                                // For now, tapping the row will handle editing
                            }
                            .contentShape(Rectangle()) // Make the whole row tappable
                            .onTapGesture {
                                editingFavorite = drink
                                showingAddFavoriteSheet = true
                            }
                        }
                        .onDelete(perform: deleteFavorite)
                        .onMove(perform: moveFavorite)
                    }
                    .listStyle(.insetGrouped) // Apple-like grouped list style
                }
            }
            .navigationTitle("Favoriten")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !favoriteDrinks.isEmpty {
                        EditButton()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        editingFavorite = nil // Ensure we are adding a new one
                        showingAddFavoriteSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddFavoriteSheet) {
                // Pass the existing favorite for editing, or nil for adding
                AddEditFavoriteView(favoriteToEdit: editingFavorite)
            }
        }
    }

    private func deleteFavorite(at offsets: IndexSet) {
        offsets.forEach { index in
            let favoriteToDelete = favoriteDrinks[index]
            modelContext.delete(favoriteToDelete)
            #if canImport(UIKit)
            triggerHapticFeedback(style: .medium)
            #else
            triggerHapticFeedback()
            #endif
            // Consider what happens to ConsumptionEntries that reference this favorite.
            // As per spec, ConsumptionEntry stores name+mg, so they remain unaffected.
        }
        // Re-evaluate order after deletion if necessary, though SwiftData handles relationships well.
        // If order was based on array index, it would need re-calculation.
        // With explicit 'order' attribute, it should be fine, but ensure consistency if items are removed.
    }

    private func moveFavorite(from source: IndexSet, to destination: Int) {
        var reorderedFavorites = favoriteDrinks
        reorderedFavorites.move(fromOffsets: source, toOffset: destination)
        
        // Update the order attribute for persistence
        for (index, favorite) in reorderedFavorites.enumerated() {
            favorite.order = index
        }
        // SwiftData should pick up these changes if FavoriteDrink is an Observable class, 
        // or trigger a save if needed, but @Query usually handles this well with direct modifications to managed objects.
        // Explicitly saving might be needed if changes aren't reflected automatically.
        // try? modelContext.save()
    }
    
    #if canImport(UIKit)
    private func triggerHapticFeedback(style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }
    #else
    private func triggerHapticFeedback(style: Any = .light) {
        // No haptic feedback on this platform
        print("Haptic feedback not available.")
    }
    #endif
}

// Placeholder for the Add/Edit sheet view
struct AddEditFavoriteView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) var dismiss
    
    var favoriteToEdit: FavoriteDrink? // Pass the favorite to edit, or nil to add a new one
    
    @State private var name: String = ""
    @State private var caffeineMg: String = ""
    @State private var iconName: String = "cup.and.saucer.fill" // Default icon
    
    // Suggested SF Symbols for drinks
    let suggestedIcons = ["cup.and.saucer.fill", "mug.fill", "takeoutbag.and.cup.and.straw.fill", "leaf.fill", "waterbottle.fill", "wineglass.fill"]

    var isEditing: Bool {
        favoriteToEdit != nil
    }
    
    var navigationTitle: String {
        isEditing ? "Favorit bearbeiten" : "Favorit hinzufügen"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Getränk Details") {
                    TextField("Name (z.B. Espresso)", text: $name)
                    HStack {
                        TextField("Koffein pro Portion", text: $caffeineMg)
                            .keyboardType(.numberPad)
                        Text("mg")
                    }
                }
                
                Section("Symbol") {
                    // Simple Icon Picker
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(suggestedIcons, id: \.self) { icon in
                                Image(systemName: icon)
                                    .font(.title2)
                                    .padding(8)
                                    .background(iconName == icon ? Color.accentColor.opacity(0.3) : Color.gray.opacity(0.1))
                                    .cornerRadius(8)
                                    .onTapGesture {
                                        iconName = icon
//                                        #if canImport(UIKit)
//                                        triggerHapticFeedback(style: .selection)
//                                        #else
                                        triggerHapticFeedback()
//                                        #endif
                                    }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    HStack {
                         Text("Aktuell ausgewählt:")
                         Spacer()
                         Image(systemName: iconName)
                             .foregroundColor(.accentColor)
                    }
                    // For power users, an option to type SF Symbol name could be added
                    // TextField("SF Symbol Name", text: $iconName)
                }
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Abbrechen") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isEditing ? "Speichern" : "Hinzufügen") {
                        saveFavorite()
                        dismiss()
                    }
                    .disabled(name.isEmpty || (Int(caffeineMg) ?? 0) <= 0)
                }
            }
            .onAppear {
                if let favorite = favoriteToEdit {
                    name = favorite.name
                    caffeineMg = "\(favorite.caffeineMg)"
                    iconName = favorite.iconName
                }
            }
        }
    }
    
    private func saveFavorite() {
        guard let caffeineAmount = Int(caffeineMg), caffeineAmount > 0, !name.isEmpty else {
            // Basic validation feedback can be improved (e.g., alerts or inline messages)
            print("Invalid input for favorite.")
            return
        }

        if let favorite = favoriteToEdit {
            // Editing existing favorite
            favorite.name = name
            favorite.caffeineMg = caffeineAmount
            favorite.iconName = iconName
        } else {
            // Adding new favorite
            // Determine the order for the new favorite
//            let newOrder = (modelContext.registeredModel(for: FavoriteDrink.self).map({$0.order}).max() ?? -1) + 1
            let newFavorite = FavoriteDrink(name: name, caffeineMg: caffeineAmount, iconName: iconName, order: 2)
            modelContext.insert(newFavorite)
        }
        #if canImport(UIKit)
        triggerHapticFeedback(style: .medium) 
        #else
        triggerHapticFeedback()
        #endif
        // SwiftData should automatically save, but an explicit save can be added if issues arise.
        // try? modelContext.save()
    }
    
    #if canImport(UIKit)
    private func triggerHapticFeedback(style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }
    #else
    private func triggerHapticFeedback(style: Any = .light) {
        // No haptic feedback on this platform
        print("Haptic feedback not available.")
    }
    #endif
}

//#Preview {
//    let config = ModelConfiguration(isStoredInMemoryOnly: true)
//    let container = try! ModelContainer(for: FavoriteDrink.self, ConsumptionEntry.self, configurations: config)
//
//    // Sample Data for FavoritesView Preview
//    let favorite1 = FavoriteDrink(name: "Espresso", caffeineMg: 80, iconName: "cup.and.saucer.fill", order: 0)
//    let favorite2 = FavoriteDrink(name: "Grüner Tee", caffeineMg: 30, iconName: "leaf.fill", order: 1)
//    let favorite3 = FavoriteDrink(name: "Cola Zero", caffeineMg: 35, iconName: "takeoutbag.and.cup.and.straw.fill", order: 2)
//    container.mainContext.insert(favorite1)
//    container.mainContext.insert(favorite2)
//    container.mainContext.insert(favorite3)
//
//    FavoritesView()
//        .modelContainer(container)
//} 
