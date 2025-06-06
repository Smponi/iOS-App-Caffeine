import Foundation
import SwiftData

@Model
final class ZeroCaffeineDay {
    @Attribute(.unique) var dateStamp: Date

    init(dateStamp: Date) {
        let calendar = Calendar.current
        self.dateStamp = calendar.startOfDay(for: dateStamp)
    }
} 