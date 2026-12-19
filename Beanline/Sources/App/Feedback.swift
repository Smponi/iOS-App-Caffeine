import BeanlineKit
import SwiftData
import SwiftUI

/// A short confirmation above the bar after an action whose result is not obvious on screen
/// or that removes something: what happened, and a way back.
///
/// Destructive actions run without asking first; the notice's "Undo" replaces the
/// confirmation dialog, as in Mail or Photos.
struct Notice: Identifiable {
    let id = UUID()
    /// SF Symbol of the drink or the action.
    let symbol: String
    let title: String
    var detail: String?
    var undo: (@MainActor () -> Void)?

    /// How long the notice stays: long enough to reach "Undo", longer with VoiceOver.
    @MainActor var duration: Duration {
        UIAccessibility.isVoiceOverRunning ? .seconds(10) : .seconds(5)
    }
}

/// Everything needed to put a deleted entry back, including its id, so the history,
/// widgets and Health see the same entry again.
struct EntrySnapshot {
    let id: UUID
    let timestamp: Date
    let drinkName: String
    let caffeineMg: Int
    let iconName: String
    let dailyLimitAtConsumptionMg: Int
    let sizeLabel: String?
    let sourceDrinkID: UUID?

    init(_ entry: ConsumptionEntry) {
        id = entry.id
        timestamp = entry.timestamp
        drinkName = entry.drinkName
        caffeineMg = entry.caffeineMg
        iconName = entry.iconName
        dailyLimitAtConsumptionMg = entry.dailyLimitAtConsumptionMg
        sizeLabel = entry.sizeLabel
        sourceDrinkID = entry.sourceDrinkID
    }

    func restore(in context: ModelContext) -> ConsumptionEntry {
        let entry = ConsumptionEntry(
            id: id,
            drinkName: drinkName,
            caffeineMg: caffeineMg,
            iconName: iconName,
            timestamp: timestamp,
            dailyLimitAtConsumptionMg: dailyLimitAtConsumptionMg,
            sizeLabel: sizeLabel,
            sourceDrinkID: sourceDrinkID
        )
        context.insert(entry)
        return entry
    }
}

/// Everything needed to put a deleted drink back where it was in the favourites.
struct DrinkSnapshot {
    let id: UUID
    let libraryID: String?
    let name: String
    let category: DrinkCategory
    let symbolName: String
    let sizes: [DrinkSize]
    let defaultSizeIndex: Int
    let isFavorite: Bool
    let favoriteOrder: Int
    let isCustom: Bool
    let createdAt: Date

    init(_ drink: DrinkDefinition) {
        id = drink.id
        libraryID = drink.libraryID
        name = drink.name
        category = drink.category
        symbolName = drink.symbolName
        sizes = drink.sizes
        defaultSizeIndex = drink.defaultSizeIndex
        isFavorite = drink.isFavorite
        favoriteOrder = drink.favoriteOrder
        isCustom = drink.isCustom
        createdAt = drink.createdAt
    }

    func restore(in context: ModelContext) {
        context.insert(DrinkDefinition(
            id: id,
            libraryID: libraryID,
            name: name,
            category: category,
            symbolName: symbolName,
            sizes: sizes,
            defaultSizeIndex: defaultSizeIndex,
            isFavorite: isFavorite,
            favoriteOrder: favoriteOrder,
            isCustom: isCustom,
            createdAt: createdAt
        ))
    }
}

/// "☕ Cappuccino eingetragen · 80 mg   Rückgängig": one glass capsule above the bar.
/// Swipe it down to dismiss it early.
struct NoticeBanner: View {
    let notice: Notice
    @Environment(AppModel.self) private var model
    @Environment(\.atmosphere) private var atmosphere
    @State private var drag: CGFloat = 0

    var body: some View {
        let palette = atmosphere.palette
        HStack(spacing: 12) {
            Image(systemName: notice.symbol)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(notice.title)
                    .font(.system(size: 15, weight: .semibold))
                if let detail = notice.detail {
                    Text(detail)
                        .font(.system(size: 13))
                        .foregroundStyle(palette.ink2)
                }
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            if notice.undo != nil {
                Button("Undo") { model.undo(notice) }
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.horizontal, 16)
                    .frame(minHeight: 40)
                    .background(palette.tabSelection, in: .capsule)
                    .contentShape(.capsule)
                    .buttonStyle(.plain)
            }
        }
        .foregroundStyle(palette.ink)
        .padding(.leading, 18)
        .padding(.trailing, notice.undo == nil ? 18 : 8)
        .frame(minHeight: 56)
        // Tinted with the sheet surface, so the content behind does not read through
        // the text.
        .glassEffect(.regular.tint(palette.sheet.opacity(0.72)).interactive(), in: .capsule)
        .offset(y: max(0, drag))
        .gesture(
            DragGesture(minimumDistance: 8)
                .onChanged { drag = $0.translation.height }
                .onEnded { value in
                    if value.translation.height > 24 {
                        model.dismissNotice(notice)
                    } else {
                        withAnimation(.smooth) { drag = 0 }
                    }
                }
        )
        .accessibilityElement(children: .contain)
    }
}
