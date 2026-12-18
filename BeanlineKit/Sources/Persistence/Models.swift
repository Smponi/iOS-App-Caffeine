import CaffeineModel
import Foundation
import SwiftData

// MARK: - Current schema

/// The schema version the app, widgets and intents work with.
public typealias CurrentSchema = SchemaV2

public typealias ConsumptionEntry = CurrentSchema.ConsumptionEntry
public typealias DrinkDefinition = CurrentSchema.DrinkDefinition
public typealias SleepRating = CurrentSchema.SleepRating
public typealias ZeroCaffeineDay = CurrentSchema.ZeroCaffeineDay

// MARK: - Value types stored in the models

/// Felt sleep quality. Raw values are persisted (V1: 1…3) and must not change.
public enum SleepQuality: Int, Codable, CaseIterable, Identifiable, Sendable {
    case bad = 1      // "Müde"
    case medium = 2   // "Okay"
    case good = 3     // "Erholt"

    public var id: Int { rawValue }

    public var label: LocalizedStringResource {
        switch self {
        case .bad: LocalizedStringResource("Tired", bundle: .beanlineKit, comment: "Sleep quality: bad night")
        case .medium: LocalizedStringResource("Okay", bundle: .beanlineKit, comment: "Sleep quality: medium night")
        case .good: LocalizedStringResource("Rested", bundle: .beanlineKit, comment: "Sleep quality: good night")
        }
    }
}

/// Where the data of a ``SleepRating`` came from. Raw values are persisted.
public enum SleepSource: Int, Codable, Sendable {
    case manual = 0
    case health = 1
    case both = 2

    public func merged(with other: SleepSource) -> SleepSource {
        self == other ? self : .both
    }
}

/// Library categories (REDESIGN § 5.4). Raw values are persisted.
public enum DrinkCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case coffee
    case tea
    case softDrinks
    case energy
    case cocoa

    public var id: String { rawValue }

    public var label: LocalizedStringResource {
        switch self {
        case .coffee: LocalizedStringResource("Coffee", bundle: .beanlineKit, comment: "Drink category")
        case .tea: LocalizedStringResource("Tea", bundle: .beanlineKit, comment: "Drink category")
        case .softDrinks: LocalizedStringResource("Mate & soft drinks", bundle: .beanlineKit, comment: "Drink category")
        case .energy: LocalizedStringResource("Energy", bundle: .beanlineKit, comment: "Drink category")
        case .cocoa: LocalizedStringResource("Cocoa & chocolate", bundle: .beanlineKit, comment: "Drink category")
        }
    }
}

/// One serving size of a drink.
public struct DrinkSize: Codable, Hashable, Sendable {
    /// Optional name such as "Doppio". If `nil`, the volume is shown instead.
    public var label: String?
    public var milligrams: Int
    public var volumeMilliliters: Int?

    public init(label: String? = nil, milligrams: Int, volumeMilliliters: Int? = nil) {
        self.label = label
        self.milligrams = milligrams
        self.volumeMilliliters = volumeMilliliters
    }

    /// "Doppio", "0,3 l", "250 ml" – or `nil` if neither label nor volume is known.
    public func displayLabel(locale: Locale = .current) -> String? {
        if let label, !label.isEmpty { return label }
        guard let volumeMilliliters else { return nil }
        let measurement = Measurement(value: Double(volumeMilliliters), unit: UnitVolume.milliliters)
        if volumeMilliliters >= 100, volumeMilliliters % 50 == 0 {
            return measurement.converted(to: .liters).formatted(
                .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1...2)))
                .locale(locale)
            )
        }
        return measurement.formatted(.measurement(width: .abbreviated, usage: .asProvided).locale(locale))
    }
}

// MARK: - Conveniences

extension SchemaV2.DrinkDefinition {
    public var category: DrinkCategory {
        get { DrinkCategory(rawValue: categoryRaw) ?? .coffee }
        set { categoryRaw = newValue.rawValue }
    }

    /// The size used for one-tap logging.
    public var defaultSize: DrinkSize {
        guard !sizes.isEmpty else { return DrinkSize(milligrams: 0) }
        return sizes[min(max(defaultSizeIndex, 0), sizes.count - 1)]
    }

    public var defaultMilligrams: Int { defaultSize.milligrams }

    /// Changes the caffeine of the default size (creating one if the drink has none).
    public func setDefaultMilligrams(_ milligrams: Int) {
        let value = max(0, milligrams)
        if sizes.isEmpty {
            sizes = [DrinkSize(milligrams: value)]
            defaultSizeIndex = 0
        } else {
            let index = min(max(defaultSizeIndex, 0), sizes.count - 1)
            sizes[index].milligrams = value
        }
    }

    /// Localised name: library drinks follow the device language, custom drinks keep their name.
    public var displayName: String {
        if let libraryID, let drink = DrinkLibrary.drink(id: libraryID) {
            return String(localized: drink.name)
        }
        return name
    }
}

extension SchemaV2.ConsumptionEntry {
    public var intake: Intake { Intake(date: timestamp, milligrams: caffeineMg) }
}

extension SchemaV2.SleepRating {
    public var source: SleepSource {
        get { sourceRaw.flatMap(SleepSource.init(rawValue:)) ?? .manual }
        set { sourceRaw = newValue.rawValue }
    }
}
