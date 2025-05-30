import Foundation
import SwiftData

@Model
final class SleepRating {
    @Attribute(.unique) var dateStamp: Date // Represents the start of the day for which sleep is rated
    var quality: SleepQuality

    init(dateStamp: Date, quality: SleepQuality) {
        self.dateStamp = dateStamp
        self.quality = quality
    }
}

enum SleepQuality: Int, Codable, CaseIterable, Identifiable {
    case bad = 1
    case medium = 2
    case good = 3

    var id: Int { self.rawValue }

    var emoji: String {
        switch self {
        case .bad:
            return "😔"
        case .medium:
            return "😐"
        case .good:
            return "😊"
        }
    }

    var description: String {
        switch self {
        case .bad:
            return "Schlecht"
        case .medium:
            return "Mittel"
        case .good:
            return "Gut"
        }
    }
} 