import Foundation
import SwiftData

@Model
final class FavoriteDrink {
    var id: UUID = UUID()
    var name: String = ""
    var caffeineMg: Int = 0
    var iconName: String = "cup.and.saucer"
    var sortOrder: Int = 0
    var createdAt: Date = Date()
    
    init(name: String, caffeineMg: Int, iconName: String = "cup.and.saucer") {
        self.name = name
        self.caffeineMg = caffeineMg
        self.iconName = iconName
    }
} 