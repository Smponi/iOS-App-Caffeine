import Foundation
import SwiftData

@Model
final class ConsumptionEntry {
    var timestamp: Date
    var drinkName: String
    var caffeineMg: Int
    var iconName: String // To store the icon at the time of logging

    // Optional: Reference to the FavoriteDrink, if logged from a favorite
    // This could be nil if the drink was a one-off or the favorite was deleted.
    var favoriteDrinkID: UUID?

    init(timestamp: Date = Date(), drinkName: String, caffeineMg: Int, iconName: String, favoriteDrinkID: UUID? = nil) {
        self.timestamp = timestamp
        self.drinkName = drinkName
        self.caffeineMg = caffeineMg
        self.iconName = iconName
        self.favoriteDrinkID = favoriteDrinkID
    }
} 