import AppIntents
import Foundation

@available(iOS 16.0, *)
struct DrinkEntity: AppEntity {
    
    static var typeDisplayRepresentation:TypeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("Getränk")
    )

    let id: UUID
    let name: String

    @MainActor
    static var defaultQuery = DrinkQuery()

    var displayRepresentation: DisplayRepresentation {
        .init(title: LocalizedStringResource(stringLiteral: name))
    }
}

@available(iOS 16.0, *)
struct DrinkQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [DrinkEntity] {
        let allDrinks = Database.allDrinks()
        return allDrinks.filter { identifiers.contains($0.id) }
            .map { DrinkEntity(id: $0.id, name: $0.name) }
    }

    @MainActor
    func suggestedEntities() async throws -> [DrinkEntity] {
        let allDrinks = Database.allDrinks()
        return allDrinks.map { DrinkEntity(id: $0.id, name: $0.name) }
    }
} 
