import SwiftUI
import SwiftData
import UIKit

struct FavoritesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FavoriteDrink.sortOrder) private var favorites: [FavoriteDrink]
    @State private var showingAddFavorite = false
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    
    var body: some View {
        NavigationStack {
            List {
                ForEach(favorites) { favorite in
                    NavigationLink(destination: FavoriteDetailView(favorite: favorite)) {
                        FavoriteRow(favorite: favorite)
                    }
                }
                .onMove(perform: moveFavorites)
                .onDelete(perform: deleteFavorites)
            }
            .navigationTitle("favorites.title")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingAddFavorite = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                
                ToolbarItem(placement: .navigationBarLeading) {
                    EditButton()
                }
            }
            .sheet(isPresented: $showingAddFavorite) {
                AddFavoriteView()
            }
        }
    }
    
    private func moveFavorites(from source: IndexSet, to destination: Int) {
        var updatedFavorites = favorites
        updatedFavorites.move(fromOffsets: source, toOffset: destination)
        
        for (index, favorite) in updatedFavorites.enumerated() {
            favorite.sortOrder = index
        }
        
        // Haptic feedback
        if hapticFeedbackEnabled {
            let impactFeedback = UIImpactFeedbackGenerator(style: .light)
            impactFeedback.impactOccurred()
        }
    }
    
    private func deleteFavorites(offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(favorites[index])
        }
        
        // Update sort order for remaining items
        let remainingFavorites = favorites.enumerated().compactMap { index, favorite in
            offsets.contains(index) ? nil : favorite
        }
        
        for (index, favorite) in remainingFavorites.enumerated() {
            favorite.sortOrder = index
        }
        
        // Haptic feedback
        if hapticFeedbackEnabled {
            let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
            impactFeedback.impactOccurred()
        }
    }
}

struct FavoriteRow: View {
    let favorite: FavoriteDrink
    
    var body: some View {
        HStack {
            Image(systemName: favorite.iconName)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 30)
            
            Text(favorite.name)
                .font(.body)
            
            Spacer()
            
            Text("\(favorite.caffeineMg) mg")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

struct AddFavoriteView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    
    @State private var name = ""
    @State private var caffeineMg = 80
    @State private var selectedIcon = "cup.and.saucer"
    
    let availableIcons = [
        "cup.and.saucer",
        "cup.and.saucer.fill",
        "mug",
        "mug.fill",
        "leaf.fill",
        "wineglass.fill",
        "bolt.fill",
        "drop.fill"
    ]
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("favorites.form.name", text: $name)
                }
                
                Section {
                    Stepper(
                        "\(caffeineMg) mg",
                        value: $caffeineMg,
                        in: 0...500,
                        step: 5
                    )
                } header: {
                    Text("favorites.form.caffeine_portion")
                }
                
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 20) {
                            ForEach(availableIcons, id: \.self) { icon in
                                Image(systemName: icon)
                                    .font(.title2)
                                    .foregroundStyle(selectedIcon == icon ? .white : .accentColor)
                                    .frame(width: 50, height: 50)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(selectedIcon == icon ? Color.accentColor : Color(uiColor: .secondarySystemGroupedBackground))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(Color(uiColor: .separator), lineWidth: selectedIcon == icon ? 0 : 1)
                                    )
                                    .onTapGesture {
                                        selectedIcon = icon
                                        
                                        // Haptic feedback
                                        if hapticFeedbackEnabled {
                                            let selectionFeedback = UISelectionFeedbackGenerator()
                                            selectionFeedback.selectionChanged()
                                        }
                                    }
                            }
                        }
                        .padding(.vertical, 5)
                    }
                } header: {
                    Text("favorites.form.symbol")
                }
            }
            .navigationTitle("favorites.add.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("common.cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("common.save") {
                        addFavorite()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
    
    private func addFavorite() {
        let newFavorite = FavoriteDrink(
            name: name,
            caffeineMg: caffeineMg,
            iconName: selectedIcon
        )
        
        // Set sort order to be at the end
        let existingFavorites = try? modelContext.fetch(FetchDescriptor<FavoriteDrink>())
        let maxSortOrder = existingFavorites?.map(\.sortOrder).max() ?? -1
        
        newFavorite.sortOrder = maxSortOrder + 1
        
        modelContext.insert(newFavorite)
        
        // Haptic feedback
        if hapticFeedbackEnabled {
            let notificationFeedback = UINotificationFeedbackGenerator()
            notificationFeedback.notificationOccurred(.success)
        }
        
        dismiss()
    }
}

struct FavoriteDetailView: View {
    @Bindable var favorite: FavoriteDrink
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    
    @State private var name: String = ""
    @State private var caffeineMg: Int = 0
    @State private var selectedIcon: String = ""
    @State private var isDeleting = false
    
    let availableIcons = [
        "cup.and.saucer",
        "cup.and.saucer.fill",
        "mug",
        "mug.fill",
        "leaf.fill",
        "wineglass.fill",
        "bolt.fill",
        "drop.fill"
    ]
    
    var body: some View {
        Form {
            Section {
                TextField("favorites.form.name", text: $name)
            }
            
            Section {
                Stepper(
                    "\(caffeineMg) mg",
                    value: $caffeineMg,
                    in: 0...500,
                    step: 5
                )
            } header: {
                Text("favorites.form.caffeine_portion")
            }
            
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 20) {
                        ForEach(availableIcons, id: \.self) { icon in
                            Image(systemName: icon)
                                .font(.title2)
                                .foregroundStyle(selectedIcon == icon ? .white : .accentColor)
                                .frame(width: 50, height: 50)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(selectedIcon == icon ? Color.accentColor : Color(uiColor: .secondarySystemGroupedBackground))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(Color(uiColor: .separator), lineWidth: selectedIcon == icon ? 0 : 1)
                                )
                                .onTapGesture {
                                    selectedIcon = icon
                                    
                                    // Haptic feedback
                                    if hapticFeedbackEnabled {
                                        let selectionFeedback = UISelectionFeedbackGenerator()
                                        selectionFeedback.selectionChanged()
                                    }
                                }
                        }
                    }
                    .padding(.vertical, 5)
                }
            } header: {
                Text("favorites.form.symbol")
            }
        }
        .navigationTitle("favorites.detail.title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .destructiveAction) {
                Button("common.delete", systemImage: "trash", role: .destructive) {
                    deleteFavorite()
                }
            }
        }
        .onAppear(perform: loadFavoriteData)
        .onDisappear {
            if !isDeleting {
                saveChanges()
            }
        }
    }
    
    private func loadFavoriteData() {
        name = favorite.name
        caffeineMg = favorite.caffeineMg
        selectedIcon = favorite.iconName
    }
    
    private func deleteFavorite() {
        isDeleting = true
        modelContext.delete(favorite)
        
        if hapticFeedbackEnabled {
            let notificationFeedback = UINotificationFeedbackGenerator()
            notificationFeedback.notificationOccurred(.success)
        }
        
        dismiss()
    }
    
    private func saveChanges() {
        favorite.name = name
        favorite.caffeineMg = caffeineMg
        favorite.iconName = selectedIcon
        
        if hapticFeedbackEnabled {
            let notificationFeedback = UINotificationFeedbackGenerator()
            notificationFeedback.notificationOccurred(.success)
        }
    }
} 
