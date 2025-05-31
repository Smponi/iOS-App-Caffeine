import Foundation
import SwiftData

@Model
public final class ConsumptionEntry {
    public var id: UUID = UUID()
    public var timestamp: Date = Date()
    public var drinkName: String = ""
    public var caffeineMg: Int = 0
    public var iconName: String = "cup.and.saucer"
    public var dailyLimitAtConsumptionMg: Int
    
    public init(drinkName: String, caffeineMg: Int, iconName: String = "cup.and.saucer", timestamp: Date = Date(), dailyLimitAtConsumptionMg: Int) {
        self.drinkName = drinkName
        self.caffeineMg = caffeineMg
        self.iconName = iconName
        self.timestamp = timestamp
        self.dailyLimitAtConsumptionMg = dailyLimitAtConsumptionMg
    }

    public convenience init() {
        self.init(drinkName: "Unknown", caffeineMg: 0, dailyLimitAtConsumptionMg: 0)
    }
} 