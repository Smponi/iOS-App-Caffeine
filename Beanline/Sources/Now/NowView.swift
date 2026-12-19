import BeanlineKit
import CaffeineModel
import SwiftData
import SwiftUI

/// "Jetzt": one number, one sentence, one line (REDESIGN § 5.1).
struct NowView: View {
    let now: Date

    @Environment(AppModel.self) private var model
    @Environment(SettingsStore.self) private var settings
    @Environment(\.atmosphere) private var atmosphere
    @Query private var entries: [ConsumptionEntry]
    @Query(filter: #Predicate<DrinkDefinition> { $0.isFavorite }, sort: \DrinkDefinition.favoriteOrder)
    private var favorites: [DrinkDefinition]
    @Query private var lastNight: [SleepRating]

    @State private var showsTotal = false
    @State private var justAnswered = false
    @State private var editing: ConsumptionEntry?

    init(now: Date) {
        self.now = now
        // Stable for the whole logical day, so the query is not rebuilt every minute.
        let since = Bedtime.logicalDayStart(containing: now, calendar: .current).addingTimeInterval(-BeanlineData.curveLookback)
        _entries = Query(filter: #Predicate<ConsumptionEntry> { $0.timestamp >= since }, sort: \ConsumptionEntry.timestamp)
        let stamp = BeanlineData.lastNightStamp(now: now)
        _lastNight = Query(filter: #Predicate<SleepRating> { $0.dateStamp == stamp })
    }

    private var intakes: [Intake] { entries.map(\.intake) }
    private var lastNightRating: SleepRating? { lastNight.first }

    var body: some View {
        let intakes = self.intakes
        let status = NowStatus.compute(
            intakes: intakes,
            now: now,
            settings: settings.snapshot,
            lastNightAnswered: lastNightRating?.quality != nil
        )
        let line = CaffeineLineModel(
            intakes: intakes,
            window: LineWindow.interval(containing: now),
            now: now,
            settings: settings.snapshot
        )
        GeometryReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, 24)
                    .padding(.trailing, -4)
                hero(status)
                    .padding(.horizontal, 24)
                    .padding(.top, 14)
                Spacer(minLength: 12)
                CaffeineLineView(model: line, status: status, beans: beans(in: line.window)) { id in
                    editing = entries.first { $0.persistentModelID == id }
                }
                drinkRow(status.phase)
                    .padding(.horizontal, 24)
                    .padding(.top, 18)
                    .padding(.bottom, 16)
            }
            .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .topLeading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        }
        .sheet(item: $editing) { entry in
            EntryEditor(entry: entry)
                .sheetChrome(atmosphere)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack {
            Text("\(now.formatted(.dateTime.weekday(.wide))) · \(now.formatted(date: .omitted, time: .shortened))")
                .sans(15, relativeTo: .subheadline, weight: .semibold)
                .foregroundStyle(atmosphere.palette.ink2)
            Spacer()
            Button {
                model.showsSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(atmosphere.palette.ink)
                    .glassCircle(40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Settings"))
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    // MARK: Hero

    @ViewBuilder
    private func hero(_ status: NowStatus) -> some View {
        let palette = atmosphere.palette
        let showsNight = status.headline == .morningQuestion && lastNightRating?.durationMinutes != nil
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { showsTotal.toggle() }
                Haptics.selection()
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(heroLabel(showsNight: showsNight))
                        .sans(15, relativeTo: .subheadline, weight: .semibold)
                        .foregroundStyle(palette.ink2)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        heroNumber(status, showsNight: showsNight)
                        heroSide(status, showsNight: showsNight)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .allowsHitTesting(!showsNight)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(showsNight ? [] : .isButton)
            .accessibilityLabel(heroAccessibilityLabel(status, showsNight: showsNight))
            .accessibilityHint(showsNight ? Text(verbatim: "") : Text(showsTotal ? "Shows the caffeine in you." : "Shows today’s total and your limit."))

            Text(sentence(status))
                .serif(22, relativeTo: .title2)
                .foregroundStyle(isOverLimit(status) ? palette.alert : palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 330, alignment: .leading)
                .padding(.top, 12)
                .contentTransition(.opacity)
                .animation(.smooth, value: status.headline)

            if status.headline == .morningQuestion || justAnswered {
                moodButtons
                    .padding(.top, 12)
            }
        }
    }

    private func heroLabel(showsNight: Bool) -> LocalizedStringKey {
        if showsNight { return "Last night" }
        return showsTotal ? "Today" : "Caffeine in you"
    }

    @ViewBuilder
    private func heroNumber(_ status: NowStatus, showsNight: Bool) -> some View {
        let palette = atmosphere.palette
        if showsNight, let minutes = lastNightRating?.durationMinutes {
            Text(String(format: "%d:%02d", minutes / 60, minutes % 60))
                .serif(116, relativeTo: .largeTitle)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text("h")
                .serif(26, relativeTo: .title)
                .foregroundStyle(palette.ink2)
        } else {
            let value = showsTotal ? status.todayTotal : Int(status.level.rounded())
            Text(value, format: .number.grouping(.never))
                .serif(116, relativeTo: .largeTitle)
                .kerning(-3)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText(value: Double(value)))
                .animation(.snappy, value: value)
            Text(verbatim: "mg")
                .serif(26, relativeTo: .title)
                .foregroundStyle(palette.ink2)
        }
    }

    @ViewBuilder
    private func heroSide(_ status: NowStatus, showsNight: Bool) -> some View {
        let palette = atmosphere.palette
        Group {
            if showsNight {
                EmptyView()
            } else if showsTotal {
                if let remaining = status.remainingToLimit {
                    Text(remaining >= 0 ? "\(remaining) left until your limit" : "\(-remaining) over your limit")
                        .foregroundStyle(remaining >= 0 ? palette.ink2 : palette.alert)
                } else {
                    Text("No limit set")
                        .foregroundStyle(palette.ink2)
                }
            } else if status.showsPending {
                Text(Copy.pending(Int(status.pending.rounded())))
                    .foregroundStyle(palette.ink2)
                    .contentTransition(.numericText())
            }
        }
        .sans(15, relativeTo: .subheadline, weight: .semibold)
        .lineLimit(2)
        .padding(.leading, 4)
    }

    private func heroAccessibilityLabel(_ status: NowStatus, showsNight: Bool) -> Text {
        if showsNight, let minutes = lastNightRating?.durationMinutes {
            let duration = Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))
            return Text("Last night: \(duration) of sleep")
        }
        if showsTotal {
            if let remaining = status.remainingToLimit {
                return remaining >= 0
                    ? Text("Today \(status.todayTotal) milligrams, \(remaining) left until your limit")
                    : Text("Today \(status.todayTotal) milligrams, \(-remaining) over your limit")
            }
            return Text("Today \(status.todayTotal) milligrams")
        }
        let level = Int(status.level.rounded())
        if status.showsPending {
            return Text("\(level) milligrams of caffeine in you, \(Int(status.pending.rounded())) more on the way")
        }
        return Text("\(level) milligrams of caffeine in you")
    }

    private func isOverLimit(_ status: NowStatus) -> Bool {
        if case .overLimit = status.headline { return true }
        return false
    }

    private func sentence(_ status: NowStatus) -> String {
        if justAnswered, status.phase == .morning, status.headline != .morningQuestion {
            return String(localized: "Thanks, noted. Have a good start to the day.")
        }
        return Copy.sentence(for: status.headline)
    }

    // MARK: Morning question

    private var moodButtons: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(SleepQuality.allCases) { quality in
                    let isSelected = lastNightRating?.quality == quality
                    Button {
                        model.rateNight(BeanlineData.lastNightStamp(now: now), quality: quality)
                        withAnimation(.smooth) { justAnswered = true }
                    } label: {
                        Text(quality.label)
                            .sans(15, relativeTo: .subheadline, weight: .semibold)
                            .foregroundStyle(isSelected ? atmosphere.palette.onPrimary : atmosphere.palette.ink)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 40)
                            .background {
                                if isSelected { Capsule().fill(atmosphere.palette.primary) }
                            }
                            .contentShape(.capsule)
                            .glassEffect(isSelected ? .identity : .regular.interactive(), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
        }
    }

    // MARK: Beans & drinks

    private func beans(in window: DateInterval) -> [CaffeineLineView.Bean] {
        entries.filter { window.contains($0.timestamp) }.map {
            CaffeineLineView.Bean(id: $0.persistentModelID, date: $0.timestamp, milligrams: $0.caffeineMg, name: $0.drinkName)
        }
    }

    @ViewBuilder
    private func drinkRow(_ phase: DayPhase) -> some View {
        let row = DrinkSuggestions.row(favorites: favorites.map(DrinkChoice.init), phase: phase)
        VStack(alignment: .leading, spacing: 10) {
            Text(rowLabel(phase))
                .sans(15, relativeTo: .subheadline, weight: .semibold)
                .foregroundStyle(atmosphere.palette.ink2)
            if row.choices.isEmpty {
                Text("Pick favorites under Drinks.")
                    .sans(15, relativeTo: .subheadline)
                    .foregroundStyle(atmosphere.palette.ink2)
            } else {
                GlassEffectContainer(spacing: 12) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(row.choices) { choice in
                            DrinkCircle(choice: choice) { model.log(choice) }
                            if !row.caffeineFreeOnly, choice.id != row.choices.last?.id { Spacer(minLength: 0) }
                        }
                        if row.caffeineFreeOnly { Spacer(minLength: 0) }
                    }
                }
            }
        }
    }

    private func rowLabel(_ phase: DayPhase) -> LocalizedStringKey {
        switch phase {
        case .morning: "Your morning"
        case .day: "Top up"
        case .evening, .night: "For the evening · caffeine-free"
        }
    }
}

/// One glass circle with name and milligrams; one tap logs.
struct DrinkCircle: View {
    let choice: DrinkChoice
    let action: () -> Void
    @Environment(\.atmosphere) private var atmosphere

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: choice.symbolName)
                    .font(.system(size: 24, weight: .regular))
                    .foregroundStyle(atmosphere.palette.ink)
                    .glassCircle(60)
                Text(choice.name)
                    .font(.system(size: 13, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Text(verbatim: "\(choice.defaultMilligrams) mg")
                    .font(.system(size: 12))
                    .foregroundStyle(atmosphere.palette.ink2)
                    .padding(.top, -4)
            }
            .frame(width: 72)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Add \(choice.name), \(choice.defaultMilligrams) milligrams"))
    }
}
