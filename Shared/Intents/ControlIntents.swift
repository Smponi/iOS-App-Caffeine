import AppIntents
import BeanlineKit
import Foundation
import SwiftData

/// Opens Beanline with the "Eingießen" sheet – the "Getränk wählen" control and the Action
/// button (REDESIGN § 6).
///
/// Compiled into the app and the widget extension; because it runs in the foreground, the
/// system always performs it in the app's process.
struct OpenPourIntent: AppIntent {
    static let title: LocalizedStringResource = "Choose a drink"
    static let description = IntentDescription("Opens Beanline to pour any drink.")
    static let supportedModes: IntentModes = .foreground(.immediate)

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        #if BEANLINE_APP
        AppNavigation.shared.request(.pour)
        #endif
        return .result()
    }
}

/// Which drink the "Getränk eintragen" control logs. Without a choice it follows the first
/// favourite, so reordering favourites in the app changes the control too.
///
/// The choice is stored as the drink's name, offered from the favourites. A plain string needs
/// no entity resolution in the extension, which proved unreliable for `AppEntity` parameters
/// ("DrinkEntity is not a registered AppEntity identifier" on iOS 26.5).
struct QuickLogControlConfiguration: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Log a drink"
    static let description = IntentDescription("Choose the drink this control logs. Without a choice it logs your first favorite.")
    static let isDiscoverable = false

    @Parameter(title: "Drink", optionsProvider: FavoriteNames())
    var drinkName: String?

    init() {}

    /// The favourites' names, in their order.
    struct FavoriteNames: DynamicOptionsProvider {
        func results() async throws -> [String] {
            let context = ModelContext(try BeanlineStore.shared.get())
            var seen = Set<String>()
            return try BeanlineData.favorites(in: context).map(\.name).filter { seen.insert($0).inserted }
        }
    }
}
