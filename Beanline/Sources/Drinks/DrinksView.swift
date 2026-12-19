import BeanlineKit
import SwiftData
import SwiftUI

/// "Getränke" (REDESIGN § 5.4): favourites in the person's order (drag to sort – the order
/// drives the circles on "Jetzt", the widgets and Siri), then the library by category.
struct DrinksView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.atmosphere) private var atmosphere
    @Query(filter: #Predicate<DrinkDefinition> { $0.isFavorite }, sort: [SortDescriptor(\DrinkDefinition.favoriteOrder), SortDescriptor(\DrinkDefinition.createdAt)])
    private var favorites: [DrinkDefinition]
    @Query(filter: #Predicate<DrinkDefinition> { $0.isCustom == true && $0.isFavorite == false }, sort: \DrinkDefinition.createdAt)
    private var otherCustomDrinks: [DrinkDefinition]

    @State private var query = ""
    @State private var category: DrinkCategory = .coffee
    @State private var editing: DrinkDefinition?
    @State private var creating = false

    private var isSearching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        List {
            header
                .plainRow(top: 12, bottom: 10)
                .listRowSeparator(.hidden)
            favoritesSection
            librarySection
            customSection
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .sheet(isPresented: $creating) {
            CustomDrinkEditor(drink: nil)
                .sheetChrome(atmosphere)
        }
        .sheet(item: $editing) { drink in
            CustomDrinkEditor(drink: drink)
                .sheetChrome(atmosphere)
        }
    }

    private var favoritesSection: some View {
        Section {
            ForEach(filteredFavorites) { drink in
                favoriteRow(drink)
                    .plainRow()
                    .moveDisabled(isSearching)
            }
            .onMove(perform: moveFavorites)
            if favorites.isEmpty {
                Text("Star drinks in the library to see them on Now.")
                    .sans(15, relativeTo: .subheadline)
                    .foregroundStyle(atmosphere.palette.ink2)
                    .plainRow()
            }
        } header: {
            sectionHeader("Favorites", note: "Order = circles on Now")
        }
    }

    private var librarySection: some View {
        Section {
            if !isSearching {
                categoryChips
                    .plainRow(bottom: 4)
            }
            ForEach(libraryDrinks) { drink in
                libraryRow(drink)
                    .plainRow()
            }
            if isSearching, libraryDrinks.isEmpty, filteredFavorites.isEmpty {
                Text("No drink found. Create your own with +.")
                    .sans(15, relativeTo: .subheadline)
                    .foregroundStyle(atmosphere.palette.ink2)
                    .plainRow()
            }
        } header: {
            sectionHeader("Library", note: nil)
        }
    }

    @ViewBuilder
    private var customSection: some View {
        if !otherCustomDrinks.isEmpty {
            Section {
                ForEach(otherCustomDrinks) { drink in
                    customRow(drink)
                        .plainRow()
                }
            } header: {
                sectionHeader("Your drinks", note: nil)
            }
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Drinks")
                    .serif(38, relativeTo: .largeTitle)
                    .kerning(-0.7)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    creating = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(atmosphere.palette.ink)
                        .glassCircle(40)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Create your own drink"))
            }
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(atmosphere.palette.ink2)
                    .accessibilityHidden(true)
                TextField("Cortado, cola, matcha …", text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .accessibilityLabel(Text("Search drinks"))
                if isSearching {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(atmosphere.palette.ink2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Clear search"))
                }
            }
            .sans(16, relativeTo: .body)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(atmosphere.palette.quietFill, in: .capsule)
        }
    }

    private func sectionHeader(_ title: LocalizedStringKey, note: LocalizedStringKey?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .sans(15, relativeTo: .subheadline, weight: .semibold)
            Spacer()
            if let note {
                Text(note)
                    .sans(12, relativeTo: .caption)
            }
        }
        .foregroundStyle(atmosphere.palette.ink2)
        .textCase(nil)
        .padding(.horizontal, 24)
        .padding(.top, 14)
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    private var categoryChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(DrinkCategory.allCases) { item in
                    Button {
                        category = item
                        Haptics.selection()
                    } label: {
                        Text(item.label)
                    }
                    .buttonStyle(ChipStyle(isSelected: category == item, height: 34))
                    .accessibilityAddTraits(category == item ? [.isSelected] : [])
                }
            }
            .padding(.trailing, 24)
        }
        .scrollIndicators(.hidden)
        .padding(.trailing, -24)
    }

    // MARK: Rows

    private var filteredFavorites: [DrinkDefinition] {
        guard isSearching else { return favorites }
        return favorites.filter { $0.displayName.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    private var libraryDrinks: [LibraryDrink] {
        let favoriteIDs = Set(favorites.compactMap(\.libraryID))
        let source = isSearching ? DrinkLibrary.search(query) : DrinkLibrary.drinks(in: category)
        return source.filter { !favoriteIDs.contains($0.id) }
    }

    private func favoriteRow(_ drink: DrinkDefinition) -> some View {
        HStack(spacing: 4) {
            Button {
                if drink.isCustom { editing = drink }
            } label: {
                DrinkRowLabel(choice: DrinkChoice(drink), iconFill: atmosphere.palette.raised.opacity(atmosphere.palette.isDark ? 0.5 : 0.6))
            }
            .buttonStyle(.plain)
            .allowsHitTesting(drink.isCustom)
            star(isOn: true, name: drink.displayName) { unfavorite(drink) }
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(atmosphere.palette.ink2)
                .frame(width: 28)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
    }

    private func libraryRow(_ drink: LibraryDrink) -> some View {
        HStack(spacing: 4) {
            DrinkRowLabel(choice: DrinkChoice(drink))
            star(isOn: false, name: String(localized: drink.name)) { favorite(drink) }
        }
    }

    private func customRow(_ drink: DrinkDefinition) -> some View {
        HStack(spacing: 4) {
            Button {
                editing = drink
            } label: {
                DrinkRowLabel(choice: DrinkChoice(drink))
            }
            .buttonStyle(.plain)
            star(isOn: false, name: drink.displayName) {
                drink.isFavorite = true
                drink.favoriteOrder = (favorites.map(\.favoriteOrder).max() ?? -1) + 1
                changed()
            }
        }
        .swipeActions {
            Button("Delete", role: .destructive) {
                context.delete(drink)
                changed()
            }
        }
    }

    private func star(isOn: Bool, name: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            Haptics.selection()
        } label: {
            Image(systemName: isOn ? "star.fill" : "star")
                .font(.system(size: 19))
                .foregroundStyle(atmosphere.palette.ink)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(isOn ? "Remove \(name) from favorites" : "Add \(name) to favorites"))
    }

    // MARK: Actions

    private func favorite(_ drink: LibraryDrink) {
        let order = (favorites.map(\.favoriteOrder).max() ?? -1) + 1
        context.insert(drink.makeDefinition(isFavorite: true, favoriteOrder: order))
        changed()
    }

    private func unfavorite(_ drink: DrinkDefinition) {
        if drink.isCustom {
            drink.isFavorite = false
        } else {
            // Library drinks are stored only while they are favourites.
            context.delete(drink)
        }
        changed()
    }

    private func moveFavorites(from source: IndexSet, to destination: Int) {
        var ordered = favorites
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, drink) in ordered.enumerated() where drink.favoriteOrder != index {
            drink.favoriteOrder = index
        }
        changed()
    }

    private func changed() {
        model.save()
        Task { await model.afterChange(startActivity: false) }
    }
}

private extension View {
    /// List rows without cards: clear background, hairline separators, canvas margins.
    func plainRow(top: CGFloat = 0, bottom: CGFloat = 0) -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: top, leading: 24, bottom: bottom, trailing: 16))
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
}

/// Create or edit a custom drink: name, symbol, category and the amount, poured like in the
/// add sheet (REDESIGN § 5.4).
struct CustomDrinkEditor: View {
    let drink: DrinkDefinition?

    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.atmosphere) private var atmosphere
    @Query(filter: #Predicate<DrinkDefinition> { $0.isFavorite }) private var favorites: [DrinkDefinition]

    @State private var name = ""
    @State private var symbol = DrinkSymbol.cup
    @State private var category: DrinkCategory = .coffee
    @State private var milligrams = 80
    @State private var confirmsDelete = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    TextField("Name", text: $name)
                        .serif(28, relativeTo: .title, weight: .medium)
                        .submitLabel(.done)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Symbol")
                            .sans(15, relativeTo: .subheadline, weight: .semibold)
                            .foregroundStyle(atmosphere.palette.ink2)
                        HStack(spacing: 0) {
                            ForEach(DrinkSymbol.pickable, id: \.self) { item in
                                Button {
                                    symbol = item
                                    Haptics.selection()
                                } label: {
                                    Image(systemName: item)
                                        .font(.system(size: 17))
                                        .foregroundStyle(symbol == item ? atmosphere.palette.onPrimary : atmosphere.palette.ink)
                                        .frame(width: 38, height: 38)
                                        .background(symbol == item ? atmosphere.palette.primary : atmosphere.palette.quietFill, in: .circle)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text(verbatim: item))
                                .accessibilityAddTraits(symbol == item ? [.isSelected] : [])
                                Spacer(minLength: 0)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Category")
                            .sans(15, relativeTo: .subheadline, weight: .semibold)
                            .foregroundStyle(atmosphere.palette.ink2)
                        Picker("Category", selection: $category) {
                            ForEach(DrinkCategory.allCases) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.menu)
                        .tint(atmosphere.palette.ink)
                    }

                    PourControl(milligrams: $milligrams, cupHeight: 150)
                        .frame(maxWidth: .infinity)

                    if drink != nil {
                        Button("Delete drink", role: .destructive) { confirmsDelete = true }
                            .foregroundStyle(atmosphere.palette.alert)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .confirmationDialog("Delete this drink?", isPresented: $confirmsDelete, titleVisibility: .visible) {
                                Button("Delete", role: .destructive) {
                                    if let drink { context.delete(drink) }
                                    finish()
                                }
                            } message: {
                                Text("Entries you already logged stay.")
                            }
                    }
                }
                .padding(24)
            }
            .navigationTitle(drink == nil ? Text("New drink") : Text("Edit drink"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .onAppear {
            guard let drink else { return }
            name = drink.name
            symbol = drink.symbolName
            category = drink.category
            milligrams = drink.defaultMilligrams
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let drink {
            drink.name = trimmed
            drink.symbolName = symbol
            drink.category = category
            drink.setDefaultMilligrams(milligrams)
        } else {
            let order = (favorites.map(\.favoriteOrder).max() ?? -1) + 1
            context.insert(DrinkDefinition(
                name: trimmed,
                category: category,
                symbolName: symbol,
                sizes: [DrinkSize(milligrams: milligrams)],
                isFavorite: true,
                favoriteOrder: order,
                isCustom: true
            ))
        }
        finish()
    }

    private func finish() {
        model.save()
        Task { await model.afterChange(startActivity: false) }
        dismiss()
    }
}
