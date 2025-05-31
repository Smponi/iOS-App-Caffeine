import Foundation
import SwiftData

@Model
public final class SleepRating {
    @Attribute(.unique) public var dateStamp: Date
    public var quality: SleepQuality

    public init(dateStamp: Date, quality: SleepQuality) {
        self.dateStamp = dateStamp
        self.quality = quality
    }

    public init() {
        self.dateStamp = Date()
        self.quality = .medium
    }
}

public enum SleepQuality: Int, Codable, CaseIterable, Identifiable {
    case bad = 1
    case medium = 2
    case good = 3

    public var id: Int { self.rawValue }

    public var emoji: String {
        switch self {
        case .bad:
            return "😔"
        case .medium:
            return "😐"
        case .good:
            return "😊"
        }
    }

    public var description: String {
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