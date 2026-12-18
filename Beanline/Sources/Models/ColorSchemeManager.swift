import BeanlineKit
import Observation
import SwiftUI

enum ColorSchemeOption: String, CaseIterable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var localizedName: LocalizedStringKey {
        switch self {
        case .system: "theme.system"
        case .light: "theme.light"
        case .dark: "theme.dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Appearance preference, persisted in the App Group defaults.
@Observable
@MainActor
final class AppearanceModel {
    var option: ColorSchemeOption {
        didSet { AppGroup.userDefaults.set(option.rawValue, forKey: SettingsKey.appearance) }
    }

    init() {
        option = ColorSchemeOption(rawValue: AppGroup.userDefaults.string(forKey: SettingsKey.appearance) ?? "") ?? .system
    }
}
