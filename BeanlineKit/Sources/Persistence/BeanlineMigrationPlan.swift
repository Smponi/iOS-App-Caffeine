import Foundation
import SwiftData

/// Migrations between the versioned schemas.
public enum BeanlineMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self]
    }

    public static var stages: [MigrationStage] {
        [migrateV1toV2]
    }

    /// V1 → V2. New attributes are optional and the new entity starts empty, so SwiftData
    /// performs the structural part as a lightweight migration. Afterwards the V1 favourites
    /// are converted into `DrinkDefinition`s, keeping their order, and the legacy rows removed.
    static var migrateV1toV2: MigrationStage {
        .custom(
            fromVersion: SchemaV1.self,
            toVersion: SchemaV2.self,
            willMigrate: nil,
            didMigrate: { context in
                let legacy = try context.fetch(FetchDescriptor<SchemaV2.FavoriteDrink>(sortBy: [SortDescriptor(\.sortOrder)]))
                for (position, favorite) in legacy.enumerated() {
                    context.insert(LegacyFavoriteConverter.drinkDefinition(from: favorite, order: position))
                    context.delete(favorite)
                }
                try context.save()
                Log.store.info("Migrated \(legacy.count) V1 favourites to drink definitions.")
            }
        )
    }
}

/// Maps a V1 favourite onto the new drink model.
enum LegacyFavoriteConverter {
    /// The five favourites V1 seeded, in German and English, mapped to library drinks so they
    /// pick up sizes and follow the device language. Everything else becomes a custom drink.
    static let seededDefaults: [String: String] = [
        "espresso": "espresso",
        "filterkaffee": "filter-coffee", "filter coffee": "filter-coffee",
        "cappuccino": "cappuccino",
        "schwarztee": "black-tea", "black tea": "black-tea",
        "energy drink": "energy-drink",
    ]

    static func drinkDefinition(from favorite: SchemaV2.FavoriteDrink, order: Int) -> SchemaV2.DrinkDefinition {
        let key = favorite.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let libraryID = seededDefaults[key],
           let drink = DrinkLibrary.drink(id: libraryID),
           drink.defaultSize.milligrams == favorite.caffeineMg {
            let definition = drink.makeDefinition(isFavorite: true, favoriteOrder: order)
            definition.id = favorite.id
            definition.createdAt = favorite.createdAt
            return definition
        }
        return SchemaV2.DrinkDefinition(
            id: favorite.id,
            name: favorite.name,
            category: category(forSymbol: favorite.iconName),
            symbolName: DrinkSymbol.migrate(favorite.iconName),
            sizes: [DrinkSize(milligrams: favorite.caffeineMg)],
            isFavorite: true,
            favoriteOrder: order,
            isCustom: true,
            createdAt: favorite.createdAt
        )
    }

    private static func category(forSymbol symbol: String) -> DrinkCategory {
        switch symbol {
        case let s where s.hasPrefix("leaf"): .tea
        case let s where s.hasPrefix("bolt"): .energy
        case let s where s.hasPrefix("wineglass"), let s where s.hasPrefix("waterbottle"): .softDrinks
        default: .coffee
        }
    }
}
