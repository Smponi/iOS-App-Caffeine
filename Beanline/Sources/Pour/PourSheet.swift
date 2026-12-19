import BeanlineKit
import CaffeineModel
import SwiftData
import SwiftUI

/// "Eingießen" (REDESIGN § 5.2): pick a drink, pour the amount, see the consequence before
/// logging, log it now or later.
struct PourSheet: View {
    let request: AppModel.PourRequest
    let now: Date

    @Environment(AppModel.self) private var model
    @Environment(SettingsStore.self) private var settings
    @Environment(\.atmosphere) private var atmosphere
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<DrinkDefinition> { $0.isFavorite }, sort: \DrinkDefinition.favoriteOrder)
    private var favorites: [DrinkDefinition]
    @Query private var recent: [ConsumptionEntry]

    @State private var drink: DrinkChoice?
    @State private var extraDrink: DrinkChoice?
    @State private var sizeIndex = 0
    @State private var milligrams = 80
    @State private var time: TimeChoice = .now
    @State private var otherDate: Date
    @State private var showsLibrary = false

    enum TimeChoice: Hashable, CaseIterable {
        case now, minus15, minus30, other

        var offset: TimeInterval? {
            switch self {
            case .now: 0
            case .minus15: -15 * 60
            case .minus30: -30 * 60
            case .other: nil
            }
        }

        var label: LocalizedStringKey {
            switch self {
            case .now: "Now"
            case .minus15: "15 min ago"
            case .minus30: "30 min ago"
            case .other: "Other"
            }
        }
    }

    init(request: AppModel.PourRequest, now: Date) {
        self.request = request
        self.now = now
        let since = now.addingTimeInterval(-BeanlineData.curveLookback - 86_400)
        _recent = Query(filter: #Predicate<ConsumptionEntry> { $0.timestamp >= since })
        _otherDate = State(initialValue: request.date ?? now)
        _time = State(initialValue: request.date == nil ? .now : .other)
    }

    private var choices: [DrinkChoice] {
        var list = favorites.prefix(5).map(DrinkChoice.init)
        if let extraDrink, !list.contains(where: { $0.id == extraDrink.id }) { list.insert(extraDrink, at: 0) }
        return Array(list.prefix(5))
    }

    private var date: Date {
        time.offset.map { now.addingTimeInterval($0) } ?? min(otherDate, now)
    }

    var body: some View {
        NavigationStack {
            content
                .navigationDestination(isPresented: $showsLibrary) {
                    LibraryPicker { picked in
                        select(picked)
                        extraDrink = picked
                        showsLibrary = false
                    }
                    .background(atmosphere.palette.sheet)
                }
                .toolbarVisibility(.hidden, for: .navigationBar)
        }
        .onAppear(perform: setUp)
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 0) {
                titleRow
                drinkRow
                    .padding(.top, 16)
                if let drink, drink.sizes.count > 1 {
                    sizeRow(drink)
                        .padding(.top, 12)
                }
                PourControl(milligrams: $milligrams)
                    .padding(.top, 18)
                Text(impactSentence)
                    .serif(19, relativeTo: .title3)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
                    .contentTransition(.opacity)
                    .accessibilityAddTraits(.updatesFrequently)
                timePicker
                    .padding(.top, 16)
                if time == .other {
                    DatePicker("Time", selection: $otherDate, in: ...now, displayedComponents: [.date, .hourAndMinute])
                        .font(.system(size: 15, weight: .semibold))
                        .padding(.top, 10)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            Button {
                guard let drink else { return }
                let size = drink.sizes.indices.contains(sizeIndex) ? drink.sizes[sizeIndex] : nil
                model.log(drink, size: size, milligrams: milligrams, at: date)
                dismiss()
            } label: {
                Text("Log · \(milligrams) mg")
            }
            .buttonStyle(PrimaryCapsuleStyle())
            .disabled(drink == nil || milligrams == 0)
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
            .background(atmosphere.palette.sheet)
        }
    }

    private var titleRow: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(drink?.name ?? String(localized: "Drink"))
                .serif(28, relativeTo: .title, weight: .medium)
                .lineLimit(2)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(atmosphere.palette.ink2)
                    .frame(width: 34, height: 34)
                    .background(atmosphere.palette.quietFill, in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Close"))
        }
    }

    private var drinkRow: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(choices) { choice in
                circle(choice.name, symbol: choice.symbolName, isSelected: drink?.id == choice.id) { select(choice) }
                Spacer(minLength: 4)
            }
            circle(String(localized: "More"), symbol: "magnifyingglass", isSelected: false) { showsLibrary = true }
                .accessibilityLabel(Text("Search all drinks"))
        }
    }

    private func circle(_ name: String, symbol: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let palette = atmosphere.palette
        return Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 20))
                    .foregroundStyle(isSelected ? palette.onPrimary : palette.ink)
                    .frame(width: 48, height: 48)
                    .background(isSelected ? palette.primary : palette.quietFill, in: .circle)
                Text(name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isSelected ? palette.ink : palette.ink2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: 58)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func sizeRow(_ drink: DrinkChoice) -> some View {
        HStack(spacing: 8) {
            ForEach(drink.sizes.indices, id: \.self) { index in
                let size = drink.sizes[index]
                Button {
                    sizeIndex = index
                    milligrams = size.milligrams
                    Haptics.selection()
                } label: {
                    Text(size.displayLabel() ?? "\(size.milligrams) mg")
                }
                .buttonStyle(ChipStyle(isSelected: sizeIndex == index && milligrams == size.milligrams, height: 32))
            }
            Spacer()
        }
    }

    private var timePicker: some View {
        let palette = atmosphere.palette
        return HStack(spacing: 4) {
            ForEach(TimeChoice.allCases, id: \.self) { choice in
                let isSelected = time == choice
                Button {
                    time = choice
                    Haptics.selection()
                } label: {
                    Text(choice.label)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background {
                            if isSelected {
                                Capsule().fill(palette.raised)
                                    .shadow(color: .black.opacity(palette.isDark ? 0.3 : 0.1), radius: 1.5, y: 1)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(4)
        .background(palette.quietFill.opacity(0.8), in: .capsule)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Time"))
    }

    // MARK: Impact

    /// "Schlafzone ab 23:20 statt 20:20." – the consequence before logging.
    private var impactSentence: String {
        let forecast = settings.snapshot.forecast
        let intakes = recent.map(\.intake)
        let before = forecast.sleepZoneStart(intakes: intakes, now: now)
        let after = forecast.sleepZoneStart(intakes: intakes + [Intake(date: date, milligrams: milligrams)], now: now)
        let round = { (d: Date?) in d.map { $0 == now ? now : $0.roundedUp(toMultipleOf: NowStatus.displayRounding) } }
        guard let afterStart = round(after) else {
            return String(localized: "The sleep zone would be out of sight today.")
        }
        let beforeStart = round(before)
        if afterStart == beforeStart {
            return afterStart == now
                ? String(localized: "You stay in the sleep zone.")
                : String(localized: "Your sleep zone stays at \(Copy.time(afterStart)).")
        }
        if beforeStart == now {
            return String(localized: "Sleep zone from \(Copy.time(afterStart)) instead of now.")
        }
        return String(localized: "Sleep zone from \(Copy.time(afterStart)) instead of \(beforeStart.map(Copy.time) ?? "–").")
    }

    // MARK: State

    private func setUp() {
        guard drink == nil else { return }
        if let preset = request.drink {
            extraDrink = favorites.contains { $0.id.uuidString == preset.id } ? nil : preset
            select(preset, haptic: false)
        } else if let first = favorites.first.map(DrinkChoice.init) {
            select(first, haptic: false)
        } else if let espresso = DrinkLibrary.drink(id: "espresso").map(DrinkChoice.init) {
            extraDrink = espresso
            select(espresso, haptic: false)
        }
    }

    private func select(_ choice: DrinkChoice, haptic: Bool = true) {
        drink = choice
        sizeIndex = choice.defaultSizeIndex
        milligrams = choice.defaultMilligrams
        if haptic { Haptics.selection() }
    }
}

/// "Mehr": the whole library, searchable.
struct LibraryPicker: View {
    let onPick: (DrinkChoice) -> Void
    @State private var query = ""
    @Environment(\.atmosphere) private var atmosphere

    var body: some View {
        List {
            ForEach(sections, id: \.category) { section in
                Section {
                    ForEach(section.drinks) { drink in
                        Button {
                            onPick(DrinkChoice(drink))
                        } label: {
                            DrinkRowLabel(choice: DrinkChoice(drink))
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                    }
                } header: {
                    Text(section.category.label)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(atmosphere.palette.ink2)
                        .textCase(nil)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Cortado, cola, matcha …"))
        .navigationTitle(Text("All drinks"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
    }

    private var sections: [(category: DrinkCategory, drinks: [LibraryDrink])] {
        let results = DrinkLibrary.search(query)
        return DrinkCategory.allCases.compactMap { category in
            let drinks = results.filter { $0.category == category }
            return drinks.isEmpty ? nil : (category, drinks)
        }
    }
}

/// Icon circle, name and "80 mg · Single, Doppio 130 mg" – shared by drink lists.
struct DrinkRowLabel: View {
    let choice: DrinkChoice
    var iconFill: Color?
    @Environment(\.atmosphere) private var atmosphere

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: choice.symbolName)
                .font(.system(size: 19))
                .frame(width: 44, height: 44)
                .background(iconFill ?? atmosphere.palette.quietFill, in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(choice.name)
                    .sans(17, relativeTo: .body, weight: .semibold)
                Text(choice.summary())
                    .sans(13, relativeTo: .footnote)
                    .foregroundStyle(atmosphere.palette.ink2)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 58)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
