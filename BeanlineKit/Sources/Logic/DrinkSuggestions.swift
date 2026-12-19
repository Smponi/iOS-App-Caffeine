import CaffeineModel
import Foundation

/// A drink that can be logged with one tap: a stored favourite/custom drink or a library drink.
///
/// `Sendable` value, so the widget provider, intents and the UI can pass it around freely.
public struct DrinkChoice: Identifiable, Hashable, Sendable {
    /// Stable identity: the definition's UUID string, or `library:<id>`.
    public var id: String
    public var name: String
    public var symbolName: String
    public var category: DrinkCategory
    public var sizes: [DrinkSize]
    public var defaultSizeIndex: Int
    /// The stored `DrinkDefinition`, if any.
    public var definitionID: UUID?
    /// The library drink, if any.
    public var libraryID: String?

    public init(
        id: String,
        name: String,
        symbolName: String,
        category: DrinkCategory,
        sizes: [DrinkSize],
        defaultSizeIndex: Int = 0,
        definitionID: UUID? = nil,
        libraryID: String? = nil
    ) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.category = category
        self.sizes = sizes.isEmpty ? [DrinkSize(milligrams: 0)] : sizes
        self.defaultSizeIndex = min(max(defaultSizeIndex, 0), self.sizes.count - 1)
        self.definitionID = definitionID
        self.libraryID = libraryID
    }

    public var defaultSize: DrinkSize { sizes[defaultSizeIndex] }
    public var defaultMilligrams: Int { defaultSize.milligrams }

    /// Practically caffeine-free (≤ 15 mg per default serving).
    public var isLowCaffeine: Bool { defaultMilligrams <= 15 }

    /// A big mug of coffee – what people reach for first in the morning.
    public var isMorningMug: Bool {
        category == .coffee && (symbolName == DrinkSymbol.mug || (defaultSize.volumeMilliliters ?? 0) >= 250)
    }

    public init(_ drink: LibraryDrink) {
        self.init(
            id: "library:\(drink.id)",
            name: String(localized: drink.name),
            symbolName: drink.symbolName,
            category: drink.category,
            sizes: drink.sizes,
            defaultSizeIndex: drink.defaultSizeIndex,
            libraryID: drink.id
        )
    }

    public init(_ definition: DrinkDefinition) {
        self.init(
            id: definition.id.uuidString,
            name: definition.displayName,
            symbolName: definition.symbolName,
            category: definition.category,
            sizes: definition.sizes,
            defaultSizeIndex: definition.defaultSizeIndex,
            definitionID: definition.id,
            libraryID: definition.libraryID
        )
    }

    /// "80 mg · Single, Doppio 130 mg" / "130 mg · 0,2 l" for list rows.
    public func summary(locale: Locale = .current) -> String {
        var parts = ["\(defaultMilligrams) mg"]
        let defaultLabel = defaultSize.displayLabel(locale: locale)
        let others = sizes.enumerated().filter { $0.offset != defaultSizeIndex }.map(\.element)
        if others.isEmpty {
            if let defaultLabel { parts.append(defaultLabel) }
        } else {
            let rest = others.map { size in
                [size.displayLabel(locale: locale), "\(size.milligrams) mg"].compactMap { $0 }.joined(separator: " ")
            }
            parts.append(([defaultLabel].compactMap { $0 } + rest).joined(separator: ", "))
        }
        return parts.joined(separator: " · ")
    }
}

/// Which drink circles "Jetzt" offers at which time of day (REDESIGN § 5.1, point 5).
public enum DrinkSuggestions {
    public static let circleCount = 4

    public struct Row: Hashable, Sendable {
        public var choices: [DrinkChoice]
        /// `true` in the evening: only (practically) caffeine-free drinks are offered.
        public var caffeineFreeOnly: Bool
    }

    /// - Parameters:
    ///   - favorites: The favourites in the person's order.
    ///   - eveningFallback: Caffeine-free drinks used when the favourites have none.
    public static func row(
        favorites: [DrinkChoice],
        phase: DayPhase,
        eveningFallback: [DrinkChoice] = DrinkLibrary.eveningFallbackIDs.compactMap(DrinkLibrary.drink(id:)).map(DrinkChoice.init),
        count: Int = circleCount
    ) -> Row {
        switch phase {
        case .morning:
            // Big mugs first, otherwise the person's order.
            let ordered = favorites.filter(\.isMorningMug) + favorites.filter { !$0.isMorningMug }
            return Row(choices: Array(ordered.prefix(count)), caffeineFreeOnly: false)
        case .day:
            // Small drinks first: in the afternoon an espresso, not a pint of filter coffee.
            let ordered = favorites.filter { !$0.isMorningMug } + favorites.filter(\.isMorningMug)
            return Row(choices: Array(ordered.prefix(count)), caffeineFreeOnly: false)
        case .evening, .night:
            var choices = favorites.filter(\.isLowCaffeine)
            for fallback in eveningFallback where choices.count < min(3, count)
                && !choices.contains(where: { $0.libraryID != nil && $0.libraryID == fallback.libraryID }) {
                choices.append(fallback)
            }
            return Row(choices: Array(choices.prefix(count)), caffeineFreeOnly: true)
        }
    }
}

extension DrinkChoice {
    /// The drink a stored name refers to (the "Getränk eintragen" control keeps a name, not an
    /// identifier): a favourite with that name first, else the library drink of that name.
    /// Case and diacritics are ignored; `nil` if nothing matches.
    public static func matching(name: String, favorites: [DrinkChoice]) -> DrinkChoice? {
        func same(_ other: String) -> Bool {
            other.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
        if let favorite = favorites.first(where: { same($0.name) }) { return favorite }
        return DrinkLibrary.search(name).map(DrinkChoice.init).first { same($0.name) }
    }
}
