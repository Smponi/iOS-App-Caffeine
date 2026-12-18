import AppIntents
import BeanlineKit
import Foundation
import SwiftData

struct DrinkEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "intent.drink.type")
    static let defaultQuery = DrinkQuery()

    let id: UUID
    let name: String
    let milligrams: Int

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(milligrams) mg")
    }
}

struct DrinkQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [DrinkEntity] {
        try favourites().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [DrinkEntity] {
        try favourites()
    }

    private func favourites() throws -> [DrinkEntity] {
        let context = ModelContext(try BeanlineStore.shared.get())
        let descriptor = FetchDescriptor<DrinkDefinition>(
            predicate: #Predicate { $0.isFavorite },
            sortBy: [SortDescriptor(\.favoriteOrder)]
        )
        return try context.fetch(descriptor).map {
            DrinkEntity(id: $0.id, name: $0.displayName, milligrams: $0.defaultMilligrams)
        }
    }
}
