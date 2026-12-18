import BeanlineKit
import UIKit

/// System feedback generators, respecting the haptics setting.
@MainActor
final class HapticManager {
    static let shared = HapticManager()

    private init() {}

    private var isEnabled: Bool {
        SettingsSnapshot.current().hapticsEnabled
    }

    func play(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }

    func selectionChanged() {
        guard isEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }
}

extension SleepQuality {
    var emoji: String {
        switch self {
        case .bad: "😔"
        case .medium: "😐"
        case .good: "😊"
        }
    }

    var description: String { String(localized: label) }
}
