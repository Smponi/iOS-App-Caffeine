import AppIntents
import BeanlineKit
import Foundation
import SwiftData

/// A drink for Siri and Shortcuts: a favourite (by UUID) or a library drink
/// (`library:<id>`), in the person's favourite order.
struct DrinkEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Drink")
    static let defaultQuery = DrinkEntityQuery()

    let id: String
    let name: String
    let milligrams: Int
    let symbolName: String

    init(_ choice: DrinkChoice) {
        id = choice.id
        name = choice.name
        milligrams = choice.defaultMilligrams
        symbolName = choice.symbolName
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(milligrams) mg", image: .init(systemName: symbolName))
    }
}

struct DrinkEntityQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [DrinkEntity] {
        let context = ModelContext(try BeanlineStore.shared.get())
        return try identifiers.compactMap { try BeanlineData.drink(id: $0, in: context) }.map(DrinkEntity.init)
    }

    func suggestedEntities() async throws -> [DrinkEntity] {
        let context = ModelContext(try BeanlineStore.shared.get())
        return try BeanlineData.favorites(in: context).map(DrinkEntity.init)
    }

    func entities(matching string: String) async throws -> [DrinkEntity] {
        let favorites = try await suggestedEntities().filter {
            $0.name.range(of: string, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
        let library = DrinkLibrary.search(string).map { DrinkEntity(DrinkChoice($0)) }
        let favoriteNames = Set(favorites.map(\.name))
        return favorites + library.filter { !favoriteNames.contains($0.name) }
    }
}
