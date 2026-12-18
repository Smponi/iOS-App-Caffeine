import BeanlineKit
import SwiftData
import SwiftUI
import UIKit

struct FavoritesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<DrinkDefinition> { $0.isFavorite }, sort: \DrinkDefinition.favoriteOrder) private var favorites: [DrinkDefinition]
    @State private var showingAddFavorite = false
    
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
            favorite.favoriteOrder = index
        }
        
        // Haptic feedback
        HapticManager.shared.play(.light)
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
            favorite.favoriteOrder = index
        }
        
        // Haptic feedback
        HapticManager.shared.notify(.warning)
    }
}

struct FavoriteRow: View {
    let favorite: DrinkDefinition
    
    var body: some View {
        HStack {
            Image(systemName: favorite.symbolName)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 30)
            
            Text(favorite.displayName)
                .font(.body)
            
            Spacer()
            
            Text("\(favorite.defaultMilligrams) mg")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

struct AddFavoriteView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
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
                                        HapticManager.shared.selectionChanged()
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
        let newFavorite = DrinkDefinition(
            name: name,
            category: .coffee,
            symbolName: selectedIcon,
            sizes: [DrinkSize(milligrams: caffeineMg)],
            isFavorite: true
        )
        
        // Set sort order to be at the end
        let existingFavorites = try? modelContext.fetch(FetchDescriptor<DrinkDefinition>())
        let maxSortOrder = existingFavorites?.map(\.favoriteOrder).max() ?? -1
        
        newFavorite.favoriteOrder = maxSortOrder + 1
        
        modelContext.insert(newFavorite)
        
        // Haptic feedback
        HapticManager.shared.notify(.success)
        
        dismiss()
    }
}

struct FavoriteDetailView: View {
    @Bindable var favorite: DrinkDefinition
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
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
                                    HapticManager.shared.selectionChanged()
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
        caffeineMg = favorite.defaultMilligrams
        selectedIcon = favorite.symbolName
    }
    
    private func deleteFavorite() {
        isDeleting = true
        modelContext.delete(favorite)
        
        HapticManager.shared.notify(.warning)
        
        dismiss()
    }
    
    private func saveChanges() {
        favorite.name = name
        favorite.setDefaultMilligrams(caffeineMg)
        favorite.symbolName = selectedIcon
        
        HapticManager.shared.notify(.success)
    }
} 
