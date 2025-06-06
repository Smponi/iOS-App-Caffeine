import SwiftUI

enum ColorSchemeOption: String, CaseIterable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var localizedName: LocalizedStringKey {
        switch self {
        case .system:
            return "theme.system"
        case .light:
            return "theme.light"
        case .dark:
            return "theme.dark"
        }
    }
    
    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

class ColorSchemeManager: ObservableObject {
    @AppStorage("colorScheme") var colorSchemeOption: ColorSchemeOption = .system {
        didSet {
            objectWillChange.send()
        }
    }
} 