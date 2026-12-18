import AppIntents
import BeanlineKit
import SwiftData

struct AddConsumptionIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.add.title"
    static let description = IntentDescription("intent.add.description")

    @Parameter(title: "intent.add.drink")
    var drink: DrinkEntity

    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let container = try BeanlineStore.shared.get()
        let context = ModelContext(container)
        let id = drink.id
        guard let definition = try context.fetch(FetchDescriptor<DrinkDefinition>(predicate: #Predicate { $0.id == id })).first else {
            throw IntentError.drinkNotFound
        }
        // The limit that applies now, from the shared settings (V1 always stored 400 here).
        let limit = SettingsSnapshot.current().dailyLimitMg
        context.insert(ConsumptionEntry(
            drinkName: definition.displayName,
            caffeineMg: definition.defaultMilligrams,
            iconName: definition.symbolName,
            dailyLimitAtConsumptionMg: limit,
            sizeLabel: definition.defaultSize.displayLabel(),
            sourceDrinkID: definition.id
        ))
        try context.save()

        let start = Calendar.current.startOfDay(for: .now)
        let today = try context.fetch(FetchDescriptor<ConsumptionEntry>(predicate: #Predicate { $0.timestamp >= start }))
        let total = today.reduce(0) { $0 + $1.caffeineMg }
        Log.intents.info("Logged \(definition.defaultMilligrams) mg via intent; today \(total) mg.")
        return .result(value: total, dialog: "intent.add.dialog \(definition.displayName) \(total)")
    }

    static var parameterSummary: some ParameterSummary {
        Summary("intent.add.summary \(\.$drink)")
    }
}

enum IntentError: Error, CustomLocalizedStringResourceConvertible {
    case drinkNotFound

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .drinkNotFound: "intent.error.drink_not_found"
        }
    }
}
