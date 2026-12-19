import AppIntents
import BeanlineKit
import SwiftData
import SwiftUI
import WidgetKit

/// "Espresso eintragen" in Control Center, on the Lock Screen and on the Action button
/// (REDESIGN § 6): logs the first favourite with one press, or the drink chosen when the
/// control is edited. Logging goes through ``QuickLogIntent``, like the widgets and the
/// Live Activity.
struct QuickLogControl: ControlWidget {
    static let kind = "BeanlineQuickLog"

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: Self.kind, provider: Provider()) { drink in
            ControlWidgetButton(action: QuickLogIntent(drinkID: drink.id)) {
                Label(drink.name, systemImage: drink.symbolName)
                    .controlWidgetActionHint(Text("Log \(drink.name)"))
            }
        }
        .displayName("Log a drink")
        .description("Logs your first favorite with one press. Edit the control to choose another drink.")
    }

    /// What the control shows and logs.
    struct Drink: Hashable, Sendable {
        let id: String
        let name: String
        let symbolName: String

        init(id: String, name: String, symbolName: String) {
            self.id = id
            self.name = name
            self.symbolName = symbolName
        }

        init(_ choice: DrinkChoice) {
            self.init(id: choice.id, name: choice.name, symbolName: choice.symbolName)
        }

        /// The library espresso, for an empty favourites list and the gallery preview.
        static var espresso: Drink {
            DrinkLibrary.drink(id: "espresso").map { Drink(DrinkChoice($0)) }
                ?? Drink(id: "library:espresso", name: "Espresso", symbolName: DrinkSymbol.cup)
        }
    }

    struct Provider: AppIntentControlValueProvider {
        func previewValue(configuration: QuickLogControlConfiguration) -> Drink {
            configuration.drinkName
                .flatMap { DrinkChoice.matching(name: $0, favorites: []) }
                .map(Drink.init) ?? .espresso
        }

        func currentValue(configuration: QuickLogControlConfiguration) async throws -> Drink {
            let context = ModelContext(try BeanlineStore.shared.get())
            let favorites = try BeanlineData.favorites(in: context)
            // A drink that was renamed or removed falls back to the first favourite.
            if let name = configuration.drinkName, let choice = DrinkChoice.matching(name: name, favorites: favorites) {
                return Drink(choice)
            }
            return favorites.first.map(Drink.init) ?? .espresso
        }
    }
}

/// "Getränk wählen": opens the app with the "Eingießen" sheet.
struct ChooseDrinkControl: ControlWidget {
    static let kind = "BeanlineChooseDrink"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenPourIntent()) {
                Label("Choose a drink", systemImage: "plus")
                    .controlWidgetActionHint(Text("Pour a drink"))
            }
        }
        .displayName("Choose a drink")
        .description("Opens Beanline to pour any drink.")
    }
}
