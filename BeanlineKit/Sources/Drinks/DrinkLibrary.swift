import Foundation

/// SF Symbols used for drinks, in the outline style of the design.
public enum DrinkSymbol {
    public static let cup = "cup.and.saucer"
    public static let mug = "mug"
    public static let togo = "takeoutbag.and.cup.and.straw"
    public static let glass = "wineglass"
    public static let bottle = "waterbottle"
    public static let leaf = "leaf"
    public static let bolt = "bolt"
    public static let pill = "pills"
    public static let chocolate = "rectangle.split.3x3"

    /// Choices offered for custom drinks.
    public static let pickable: [String] = [cup, mug, togo, glass, bottle, leaf, bolt, chocolate]

    /// Maps V1 icon names (mostly `.fill` variants) to the outline set.
    public static func migrate(_ legacy: String) -> String {
        let outline = legacy.hasSuffix(".fill") ? String(legacy.dropLast(5)) : legacy
        return outline.isEmpty ? cup : outline
    }
}

/// A drink of the built-in library.
public struct LibraryDrink: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: LocalizedStringResource
    public let category: DrinkCategory
    public let symbolName: String
    public let sizes: [DrinkSize]
    public let defaultSizeIndex: Int

    public var defaultSize: DrinkSize { sizes[defaultSizeIndex] }

    /// Practically caffeine-free (≤ 15 mg per default serving): offered in the evening.
    public var isLowCaffeine: Bool { defaultSize.milligrams <= 15 }

    public static func == (lhs: LibraryDrink, rhs: LibraryDrink) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }

    /// A new stored definition for this library drink.
    public func makeDefinition(isFavorite: Bool, favoriteOrder: Int) -> DrinkDefinition {
        DrinkDefinition(
            libraryID: id,
            name: String(localized: name),
            category: category,
            symbolName: symbolName,
            sizes: sizes,
            defaultSizeIndex: defaultSizeIndex,
            isFavorite: isFavorite,
            favoriteOrder: favoriteOrder,
            isCustom: false
        )
    }
}

/// The built-in drink database (REDESIGN § 5.4).
///
/// Values are typical servings in German-speaking countries, based on EFSA's 2015 caffeine
/// opinion and common labelling; real drinks vary. Labels like "Single" stay untranslated.
public enum DrinkLibrary {
    public static func drink(id: String) -> LibraryDrink? { byID[id] }

    public static func drinks(in category: DrinkCategory) -> [LibraryDrink] {
        all.filter { $0.category == category }
    }

    /// Library drinks whose localised name contains `query` (case- and diacritic-insensitive).
    public static func search(_ query: String, locale: Locale = .current) -> [LibraryDrink] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return all }
        return all.filter {
            String(localized: $0.name).range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive], locale: locale) != nil
        }
    }

    /// Favourites seeded on first launch, in order.
    public static let defaultFavoriteIDs = ["espresso", "filter-coffee", "flat-white", "black-tea", "mate"]

    /// Drinks suggested in the evening when the favourites contain nothing caffeine-free.
    public static let eveningFallbackIDs = ["decaf", "herbal-tea", "cocoa"]

    private static let byID: [String: LibraryDrink] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    // swiftlint:disable line_length
    public static let all: [LibraryDrink] = [
        // Coffee
        make("espresso", "Espresso", .coffee, DrinkSymbol.cup, [s("Single", 80, 30), s("Doppio", 130, 60)]),
        make("ristretto", "Ristretto", .coffee, DrinkSymbol.cup, [s("Single", 65, 20), s("Doppio", 110, 40)]),
        make("lungo", "Lungo", .coffee, DrinkSymbol.cup, [s(nil, 100, 110)]),
        make("americano", "Americano", .coffee, DrinkSymbol.mug, [s(nil, 120, 250), s(nil, 180, 350)]),
        make("filter-coffee", "Filter coffee", .coffee, DrinkSymbol.mug, [s(nil, 120, 250), s(nil, 170, 350)]),
        make("french-press", "French press", .coffee, DrinkSymbol.mug, [s(nil, 130, 250)]),
        make("cappuccino", "Cappuccino", .coffee, DrinkSymbol.cup, [s(nil, 80, 180), s(nil, 130, 300)]),
        make("flat-white", "Flat White", .coffee, DrinkSymbol.cup, [s(nil, 130, 200)]),
        make("cortado", "Cortado", .coffee, DrinkSymbol.cup, [s(nil, 80, 100)]),
        make("macchiato", "Espresso macchiato", .coffee, DrinkSymbol.cup, [s(nil, 80, 40)]),
        make("latte-macchiato", "Latte macchiato", .coffee, DrinkSymbol.glass, [s(nil, 80, 300), s("Doppio", 130, 400)]),
        make("caffe-latte", "Caffè latte", .coffee, DrinkSymbol.mug, [s(nil, 80, 300), s("Doppio", 130, 400)]),
        make("mocha", "Caffè mocha", .coffee, DrinkSymbol.mug, [s(nil, 95, 300)]),
        make("cold-brew", "Cold Brew", .coffee, DrinkSymbol.glass, [s(nil, 200, 300)]),
        make("nitro-cold-brew", "Nitro Cold Brew", .coffee, DrinkSymbol.glass, [s(nil, 210, 350)]),
        make("iced-coffee", "Iced coffee", .coffee, DrinkSymbol.togo, [s(nil, 90, 300)]),
        make("iced-latte", "Iced latte", .coffee, DrinkSymbol.togo, [s(nil, 80, 350), s("Doppio", 130, 450)]),
        make("frappe", "Frappé", .coffee, DrinkSymbol.togo, [s(nil, 90, 300)]),
        make("espresso-tonic", "Espresso tonic", .coffee, DrinkSymbol.glass, [s(nil, 80, 250)]),
        make("affogato", "Affogato", .coffee, DrinkSymbol.cup, [s(nil, 80, 100)]),
        make("turkish-coffee", "Turkish coffee", .coffee, DrinkSymbol.cup, [s(nil, 60, 60)]),
        make("instant-coffee", "Instant coffee", .coffee, DrinkSymbol.mug, [s(nil, 70, 250)]),
        make("coffee-to-go", "Coffee to go", .coffee, DrinkSymbol.togo, [s(nil, 140, 300), s(nil, 190, 400)]),
        make("decaf", "Decaf", .coffee, DrinkSymbol.cup, [s(nil, 3, 250)]),
        make("decaf-espresso", "Decaf espresso", .coffee, DrinkSymbol.cup, [s(nil, 2, 30)]),

        // Tea
        make("black-tea", "Black tea", .tea, DrinkSymbol.leaf, [s(nil, 50, 250), s(nil, 70, 350)]),
        make("earl-grey", "Earl Grey", .tea, DrinkSymbol.leaf, [s(nil, 50, 250)]),
        make("english-breakfast", "English Breakfast", .tea, DrinkSymbol.leaf, [s(nil, 55, 250)]),
        make("assam", "Assam", .tea, DrinkSymbol.leaf, [s(nil, 60, 250)]),
        make("darjeeling", "Darjeeling", .tea, DrinkSymbol.leaf, [s(nil, 45, 250)]),
        make("green-tea", "Green tea", .tea, DrinkSymbol.leaf, [s(nil, 30, 250)]),
        make("sencha", "Sencha", .tea, DrinkSymbol.leaf, [s(nil, 30, 250)]),
        make("matcha", "Matcha", .tea, DrinkSymbol.leaf, [s(nil, 70, 100)]),
        make("matcha-latte", "Matcha latte", .tea, DrinkSymbol.mug, [s(nil, 70, 300)]),
        make("oolong", "Oolong", .tea, DrinkSymbol.leaf, [s(nil, 35, 250)]),
        make("white-tea", "White tea", .tea, DrinkSymbol.leaf, [s(nil, 20, 250)]),
        make("chai-latte", "Chai latte", .tea, DrinkSymbol.mug, [s(nil, 50, 300)]),
        make("yerba-mate", "Yerba mate", .tea, DrinkSymbol.leaf, [s(nil, 80, 250)]),
        make("bubble-tea", "Bubble tea", .tea, DrinkSymbol.togo, [s(nil, 50, 500)]),
        make("herbal-tea", "Herbal tea", .tea, DrinkSymbol.leaf, [s(nil, 0, 250)]),
        make("rooibos", "Rooibos", .tea, DrinkSymbol.leaf, [s(nil, 0, 250)]),
        make("peppermint-tea", "Peppermint tea", .tea, DrinkSymbol.leaf, [s(nil, 0, 250)]),

        // Mate & soft drinks
        make("mate", "Mate", .softDrinks, DrinkSymbol.bottle, [s(nil, 80, 330), s(nil, 100, 500)]),
        make("cola", "Cola", .softDrinks, DrinkSymbol.glass, [s(nil, 32, 330), s(nil, 50, 500)]),
        make("cola-zero", "Cola Zero", .softDrinks, DrinkSymbol.glass, [s(nil, 32, 330), s(nil, 48, 500)]),
        make("cola-light", "Cola light", .softDrinks, DrinkSymbol.glass, [s(nil, 42, 330)]),
        make("cola-mix", "Cola mix", .softDrinks, DrinkSymbol.bottle, [s(nil, 20, 500)]),
        make("craft-cola", "Craft cola", .softDrinks, DrinkSymbol.bottle, [s(nil, 80, 330)]),
        make("iced-tea", "Iced tea", .softDrinks, DrinkSymbol.bottle, [s(nil, 25, 500)]),
        make("guarana-soda", "Guarana soda", .softDrinks, DrinkSymbol.bottle, [s(nil, 30, 330)]),
        make("coffee-soda", "Coffee soda", .softDrinks, DrinkSymbol.bottle, [s(nil, 60, 330)]),

        // Energy
        make("energy-drink", "Energy drink", .energy, DrinkSymbol.bolt, [s(nil, 80, 250)]),
        make("energy-drink-large", "Energy drink, large", .energy, DrinkSymbol.bolt, [s(nil, 160, 500)]),
        make("energy-drink-sugarfree", "Energy drink, sugar-free", .energy, DrinkSymbol.bolt, [s(nil, 80, 250)]),
        make("energy-shot", "Energy shot", .energy, DrinkSymbol.bolt, [s(nil, 200, 60)]),
        make("caffeine-tablet", "Caffeine tablet", .energy, DrinkSymbol.pill, [s(nil, 200, nil), s("½", 100, nil)]),
        make("pre-workout", "Pre-workout", .energy, DrinkSymbol.bolt, [s(nil, 200, 300)]),

        // Cocoa & chocolate
        make("cocoa", "Cocoa", .cocoa, DrinkSymbol.mug, [s(nil, 10, 250)]),
        make("hot-chocolate", "Hot chocolate", .cocoa, DrinkSymbol.mug, [s(nil, 15, 300)]),
        make("dark-chocolate", "Dark chocolate", .cocoa, DrinkSymbol.chocolate, [s("25 g", 20, nil), s("50 g", 40, nil), s("100 g", 80, nil)], default: 1),
        make("milk-chocolate", "Milk chocolate", .cocoa, DrinkSymbol.chocolate, [s("50 g", 10, nil), s("100 g", 20, nil)]),
    ]
    // swiftlint:enable line_length

    private static func make(
        _ id: String,
        _ name: String.LocalizationValue,
        _ category: DrinkCategory,
        _ symbol: String,
        _ sizes: [DrinkSize],
        default defaultIndex: Int = 0
    ) -> LibraryDrink {
        LibraryDrink(
            id: id,
            name: LocalizedStringResource(name, table: "Drinks", bundle: .beanlineKit),
            category: category,
            symbolName: symbol,
            sizes: sizes,
            defaultSizeIndex: defaultIndex
        )
    }

    private static func s(_ label: String?, _ milligrams: Int, _ milliliters: Int?) -> DrinkSize {
        DrinkSize(label: label, milligrams: milligrams, volumeMilliliters: milliliters)
    }
}
