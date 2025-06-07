import AppIntents
import SwiftUI

@available(iOS 16.0, *)
struct AddConsumptionIntent: AppIntent {
    static var title: LocalizedStringResource = "Koffein-Konsum hinzufügen"
    static var description = IntentDescription(
      "Fügt einen Konsumeintrag für das gewählte Getränk hinzu und zeigt die aktuelle Tages-Summe an."
    )

    @Parameter(title: "Getränk")
    var drink: DrinkEntity

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        // 1) Erzeuge neuen Eintrag
        let caffeine = Database.caffeineForDrink(id: drink.id)
        let entry = ConsumptionEntry(
          drinkName: drink.name,
          caffeineMg: caffeine,
          dailyLimitAtConsumptionMg: Database.dailyLimit()
        )
        Database.add(entry: entry)

        // 2) Feedback für Siri
        let formatString = NSLocalizedString("intent.added_drink", comment: "Siri feedback for adding a drink")
        let message = String(format: formatString, drink.name)

        return .result(
            value: drink.name,
            dialog: .init(stringLiteral: message)
        )
    }

    static var parameterSummary: some ParameterSummary {
        Summary("Füge \(\.$drink) hinzu")
    }
} 