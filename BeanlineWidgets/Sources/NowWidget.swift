import AppIntents
import BeanlineKit
import CaffeineModel
import SwiftData
import SwiftUI
import WidgetKit

// MARK: - Timeline

struct NowEntry: TimelineEntry {
    let date: Date
    let status: NowStatus
    let line: CaffeineLineModel
    let quickDrinks: [DrinkChoice]
}

/// Precomputes the curve every 15 minutes until the sleep zone (REDESIGN § 6): the model is
/// deterministic, so the widgets stay current without the app.
struct NowProvider: TimelineProvider {
    func placeholder(in context: Context) -> NowEntry {
        Self.sample()
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (NowEntry) -> Void) {
        if context.isPreview {
            completion(Self.sample())
        } else {
            completion(Self.load(at: .now)?.entries.first ?? Self.sample())
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<NowEntry>) -> Void) {
        let now = Date.now
        guard let result = Self.load(at: now) else {
            completion(Timeline(entries: [Self.sample()], policy: .after(now.addingTimeInterval(WidgetTimelinePlanner.interval))))
            return
        }
        completion(Timeline(entries: result.entries, policy: .after(result.plan.reloadAfter)))
    }

    /// Reads the shared store once and evaluates the curve at every planned date.
    static func load(at now: Date) -> (entries: [NowEntry], plan: WidgetTimelinePlanner.Plan)? {
        guard let container = try? BeanlineStore.shared.get() else {
            Log.widgets.error("Widget could not open the store.")
            return nil
        }
        let context = ModelContext(container)
        let settings = SettingsSnapshot.current()
        let calendar = Calendar.current
        let intakes = (try? BeanlineData.intakes(around: now, in: context)) ?? []
        let favorites = (try? BeanlineData.favorites(in: context)) ?? []
        let first = NowStatus.compute(intakes: intakes, now: now, settings: settings, lastNightAnswered: true, calendar: calendar)
        let nextDay = LineWindow.interval(containing: now, calendar: calendar).start.addingTimeInterval(24 * 3600)
        let plan = WidgetTimelinePlanner.plan(now: now, sleepZoneStart: first.sleepZoneStart, nextDayStart: nextDay)
        let entries = plan.dates.map { date in
            let status = date == now ? first : NowStatus.compute(intakes: intakes, now: date, settings: settings, lastNightAnswered: true, calendar: calendar)
            let row = DrinkSuggestions.row(favorites: favorites, phase: status.phase, count: 3)
            return NowEntry(
                date: date,
                status: status,
                line: CaffeineLineModel(intakes: intakes, window: LineWindow.interval(containing: date, calendar: calendar), now: date, settings: settings, step: 10 * 60),
                quickDrinks: row.choices
            )
        }
        return (entries, plan)
    }

    /// The canvas day: 07:30 120 mg, 10:15 80 mg, 13:00 80 mg.
    static var sampleIntakes: [Intake] {
        let day = Calendar.current.startOfDay(for: .now)
        return [Intake(date: day.addingTimeInterval(7.5 * 3600), milligrams: 120), Intake(date: day.addingTimeInterval(10.25 * 3600), milligrams: 80), Intake(date: day.addingTimeInterval(13 * 3600), milligrams: 80)]
    }

    /// The canvas afternoon, for the gallery and placeholders.
    static func sample() -> NowEntry {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: .now)
        let now = day.addingTimeInterval(15 * 3600 + 20 * 60)
        let intakes = sampleIntakes
        let settings = SettingsSnapshot(halfLifeHours: 4, bedtime: Bedtime(hour: 23, minute: 30))
        let drinks = ["espresso", "flat-white", "black-tea"].compactMap(DrinkLibrary.drink(id:)).map(DrinkChoice.init)
        return NowEntry(
            date: now,
            status: NowStatus.compute(intakes: intakes, now: now, settings: settings, lastNightAnswered: true, calendar: calendar),
            line: CaffeineLineModel(intakes: intakes, window: LineWindow.interval(containing: now, calendar: calendar), now: now, settings: settings, step: 10 * 60),
            quickDrinks: drinks
        )
    }
}

// MARK: - Widget

struct NowWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BeanlineNow", provider: NowProvider()) { entry in
            NowWidgetView(entry: entry)
        }
        .configurationDisplayName("Caffeine now")
        .description("How much caffeine is in you and when your sleep zone begins.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

struct NowWidgetView: View {
    let entry: NowEntry
    /// Overrides the environment's family (the debug widget gallery renders all sizes).
    var familyOverride: WidgetFamily?
    @Environment(\.widgetFamily) private var environmentFamily
    @Environment(\.colorScheme) private var colorScheme

    private var atmosphere: Atmosphere {
        Atmosphere(phase: entry.status.phase, colorScheme: colorScheme)
    }

    private var family: WidgetFamily { familyOverride ?? environmentFamily }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            case .systemMedium: medium
            default: small
            }
        }
        .widgetURL(URL(string: "beanline://now"))
    }

    private var level: Int { Int(entry.status.level.rounded()) }

    private var sleepText: String {
        if entry.status.isInSleepZone { return Copy.inSleepZone }
        if let start = entry.status.sleepZoneStart { return Copy.sleepZone(from: start) }
        return Copy.sleepZone
    }

    // MARK: Home screen

    private var small: some View {
        let palette = atmosphere.palette
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Text(Copy.caffeineInYou)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.ink2)
                Spacer(minLength: 4)
                if let drink = entry.quickDrinks.first {
                    QuickLogButton(drink: drink, palette: palette, showsName: false)
                        .padding(.top, -4)
                        .padding(.trailing, -4)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(level, format: .number.grouping(.never))
                    .font(.system(size: 46, design: .serif))
                    .kerning(-1)
                    .contentTransition(.numericText(value: Double(level)))
                Text(verbatim: "mg")
                    .font(.system(size: 16, design: .serif))
                    .foregroundStyle(palette.ink2)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            MiniCaffeineLine(model: entry.line, style: .init(palette: palette))
                .frame(height: 34)
                .padding(.top, 6)
            Spacer(minLength: 0)
            Text(sleepText)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.sleepInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(palette.ink)
        .containerBackground(for: .widget) { atmosphere.gradient }
        .accessibilityElement(children: .combine)
    }

    private var medium: some View {
        let palette = atmosphere.palette
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(sleepText)
                    .font(.system(size: 19, design: .serif))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                Text(verbatim: "\(level) mg · \(Copy.todayTotal(entry.status.todayTotal))")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.ink2)
                    .lineLimit(1)
            }
            MiniCaffeineLine(model: entry.line, style: .init(line: palette.line, sleepFill: palette.sleepFill, lineWidth: 2.4, dotRadius: 4.5, dotRing: atmosphere.middle))
                .frame(maxHeight: .infinity)
            if !entry.quickDrinks.isEmpty {
                HStack(spacing: 6) {
                    ForEach(entry.quickDrinks) { drink in
                        QuickLogButton(drink: drink, palette: palette, showsName: true)
                    }
                }
            }
        }
        .foregroundStyle(palette.ink)
        .containerBackground(for: .widget) { atmosphere.gradient }
    }

    // MARK: Lock screen

    private var circular: some View {
        Gauge(value: min(entry.status.level, gaugeMax), in: 0...gaugeMax) {
            Text(verbatim: "mg")
        } currentValueLabel: {
            Text(level, format: .number.grouping(.never))
        }
        .gaugeStyle(.accessoryCircular)
        .widgetAccentable()
        .containerBackground(for: .widget) { AccessoryWidgetBackground() }
        .accessibilityLabel(Text("\(level) milligrams of caffeine in you"))
    }

    private var gaugeMax: Double {
        max(200, Double(entry.status.dailyLimit) / 2, entry.status.level)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            if entry.status.isInSleepZone {
                Text(Copy.inSleepZone)
                    .font(.headline)
                    .widgetAccentable()
            } else {
                Text(Copy.sleepZoneFrom)
                    .font(.caption.weight(.semibold))
                Text(entry.status.sleepZoneStart.map(Copy.time) ?? "–")
                    .font(.headline)
                    .widgetAccentable()
            }
            MiniCaffeineLine(model: entry.line, style: .init(line: .primary, sleepFill: .primary.opacity(0.18), lineWidth: 1.8, futureOpacity: 0.35, dotRadius: 3))
                .frame(height: 20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { Color.clear }
        .accessibilityElement(children: .combine)
    }
}

/// A one-tap logging button inside a widget.
struct QuickLogButton: View {
    let drink: DrinkChoice
    let palette: BeanlinePalette
    let showsName: Bool

    var body: some View {
        Button(intent: QuickLogIntent(drinkID: drink.id)) {
            HStack(spacing: 4) {
                Image(systemName: drink.symbolName)
                    .font(.system(size: 13, weight: .medium))
                if showsName {
                    Text(drink.name)
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .foregroundStyle(palette.ink)
            .frame(maxWidth: showsName ? .infinity : nil, minHeight: 30)
            .frame(minWidth: 30)
            .padding(.horizontal, showsName ? 8 : 0)
            .background(palette.quietFill, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Add \(drink.name), \(drink.defaultMilligrams) milligrams"))
    }
}

#Preview(as: .systemSmall) {
    NowWidget()
} timeline: {
    NowProvider.sample()
}

#Preview(as: .systemMedium) {
    NowWidget()
} timeline: {
    NowProvider.sample()
}
