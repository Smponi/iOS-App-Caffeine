import Foundation
import SwiftData

@Model
final class ConsumptionEntry {
    var id: UUID = UUID()
    var timestamp: Date = Date()
    var drinkName: String = ""
    var caffeineMg: Int = 0
    var iconName: String = "cup.and.saucer"
    
    init(drinkName: String, caffeineMg: Int, iconName: String = "cup.and.saucer", timestamp: Date = Date()) {
        self.drinkName = drinkName
        self.caffeineMg = caffeineMg
        self.iconName = iconName
        self.timestamp = timestamp
    }
} 