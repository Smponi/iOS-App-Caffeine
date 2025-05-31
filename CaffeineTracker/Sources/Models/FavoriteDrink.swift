import Foundation
import SwiftData

@Model
public final class FavoriteDrink {
    public var id: UUID = UUID()
    public var name: String = ""
    public var caffeineMg: Int = 0
    public var iconName: String = "cup.and.saucer"
    public var sortOrder: Int = 0
    public var createdAt: Date = Date()
    
    public init(name: String, caffeineMg: Int, iconName: String = "cup.and.saucer") {
        self.name = name
        self.caffeineMg = caffeineMg
        self.iconName = iconName
    }
    
    public init() {}
}
