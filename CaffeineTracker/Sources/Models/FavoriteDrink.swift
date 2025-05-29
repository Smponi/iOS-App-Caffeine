import Foundation
import SwiftData

@Model
final class FavoriteDrink {
    var id: UUID
    var name: String
    var caffeineMg: Int
    var iconName: String
    var order: Int // For reordering in the favorites list
    // Optional: var category: String?

    init(id: UUID = UUID(), name: String = "", caffeineMg: Int = 0, iconName: String = "cup.and.saucer.fill", order: Int = 0) {
        self.id = id
        self.name = name
        self.caffeineMg = caffeineMg
        self.iconName = iconName
        self.order = order
    }
} 
