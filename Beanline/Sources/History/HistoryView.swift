import BeanlineKit
import CaffeineModel
import SwiftData
import SwiftUI

/// "Verlauf" (REDESIGN § 5.3): a sentence about the week, then one line per day.
struct HistoryView: View {
    let now: Date

    @Environment(AppModel.self) private var model
    @Environment(SettingsStore.self) private var settings
    @Environment(\.atmosphere) private var atmosphere
    @Query(sort: \ConsumptionEntry.timestamp) private var entries: [ConsumptionEntry]
    @Query private var zeroDays: [ZeroCaffeineDay]
    @Query private var ratings: [SleepRating]

    @State private var mode: Mode = .week
    @State private var month = MonthCalendar.start(ofMonthContaining: .now)
    @State private var expandedDay: Date?
    @State private var visibleDays = 28
    @State private var editing: ConsumptionEntry?

    /// Woche = one line per day; Monat = calendar (REDESIGN § 5.3).
    enum Mode: Hashable {
        case week, month
    }

    /// One scale for every day, so days compare at a glance (canvas: 260 mg).
    static let sharedYMax = 260.0

    private var calendar: Calendar { .current }

    var body: some View {
        let data = HistoryData(entries: entries, zeroDays: zeroDays, ratings: ratings, defaultLimit: settings.dailyLimitMg, now: now, calendar: calendar)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header(data)
                    .padding(.bottom, 22)
                switch mode {
                case .week: weekContent(data)
                case .month: MonthSection(month: $month, data: data, now: now, edit: { editing = $0 })
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .sheet(item: $editing) { entry in
            EntryEditor(entry: entry)
                .sheetChrome(atmosphere)
        }
    }

    @ViewBuilder
    private func weekContent(_ data: HistoryData) -> some View {
        ForEach(weeks(data), id: \.start) { week in
            if week.index > 0 {
                Text(weekTitle(week))
                    .sans(15, relativeTo: .subheadline, weight: .semibold)
                    .foregroundStyle(atmosphere.palette.ink2)
                    .padding(.top, 26)
                    .padding(.bottom, 6)
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(week.days, id: \.self) { day in
                DayRow(
                    day: day,
                    data: data,
                    settings: settings.snapshot,
                    isToday: calendar.isDate(day, inSameDayAs: now),
                    now: now,
                    isExpanded: expandedDay == day,
                    toggle: {
                        withAnimation(.smooth) { expandedDay = expandedDay == day ? nil : day }
                    },
                    edit: { editing = $0 }
                )
            }
        }
        if data.firstDay < earliestVisibleDay {
            Button("Show earlier days") { visibleDays += 28 }
                .buttonStyle(ChipStyle(isSelected: false))
                .frame(maxWidth: .infinity)
                .padding(.top, 20)
        }
    }

    private var earliestVisibleDay: Date {
        calendar.date(byAdding: .day, value: -(visibleDays - 1), to: calendar.startOfDay(for: now)) ?? now
    }

    // MARK: Header

    private func header(_ data: HistoryData) -> some View {
        let palette = atmosphere.palette
        let today = calendar.startOfDay(for: now)
        let weekStart = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        let streak = DailyStats.streak(trackedDays: data.trackedDays, today: now, calendar: calendar)
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Group {
                    switch mode {
                    case .week: Text((weekStart..<today.addingTimeInterval(1)).formatted(.interval.day().month(.wide)))
                    case .month: Text(month.formatted(.dateTime.year()))
                    }
                }
                .sans(15, relativeTo: .subheadline, weight: .semibold)
                .foregroundStyle(palette.ink2)
                Spacer()
                if streak > 1 {
                    Label {
                        Text("\(streak) days in a row")
                    } icon: {
                        Image(systemName: "flame")
                    }
                    .labelStyle(.titleAndIcon)
                    .sans(13, relativeTo: .footnote, weight: .semibold)
                    .foregroundStyle(palette.ink2)
                }
            }
            modeMenu
                .padding(.top, 6)
            switch mode {
            case .week:
                // The insight is the second sentence: the first thing one reads (§ 5.3).
                let insight = Insights.analyze(records: data.records, today: now, settings: settings.snapshot, calendar: calendar)
                summary(weekSentence(data) + " " + Insights.sentence(for: insight, calendar: calendar))
                if let footnote = Insights.footnote(for: insight) {
                    Text(footnote)
                        .sans(12, relativeTo: .caption)
                        .foregroundStyle(palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                }
            case .month:
                summary(monthSentence(data))
            }
        }
    }

    private func summary(_ text: String) -> some View {
        Text(text)
            .serif(20, relativeTo: .title3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
            .contentTransition(.opacity)
    }

    /// The title is the switch between week and month: "Diese Woche ⌄" / "Dezember ⌄".
    private var modeMenu: some View {
        Menu {
            Picker(selection: $mode.animation(.smooth)) {
                Label("Week", systemImage: "list.bullet").tag(Mode.week)
                Label("Month", systemImage: "calendar").tag(Mode.month)
            } label: {
                EmptyView()
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(mode == .week ? String(localized: "This week") : month.formatted(.dateTime.month(.wide)))
                    .serif(38, relativeTo: .largeTitle)
                    .kerning(-0.7)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "chevron.down")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(atmosphere.palette.ink2)
            }
            .foregroundStyle(atmosphere.palette.ink)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(mode == .week ? String(localized: "This week") : month.formatted(.dateTime.month(.wide).year())))
        .accessibilityHint(Text("Switches between week and month."))
        .accessibilityAddTraits(.isHeader)
        .onChange(of: mode) { _, newMode in
            if newMode == .month { month = MonthCalendar.start(ofMonthContaining: now, calendar: calendar) }
        }
    }

    private func monthSentence(_ data: HistoryData) -> String {
        let summary = MonthCalendar.summary(of: data.records, monthContaining: month, today: now, calendar: calendar)
        guard summary.trackedDays > 0 else { return String(localized: "Nothing logged this month.") }
        var parts = [String(localized: "On average \(summary.averageMg) mg a day.")]
        if summary.caffeineFreeDays > 0 { parts.append(String(localized: "\(summary.caffeineFreeDays) caffeine-free days.")) }
        if summary.overLimitDays > 0 { parts.append(String(localized: "\(summary.overLimitDays) days over your limit.")) }
        return parts.joined(separator: " ")
    }

    private func weekSentence(_ data: HistoryData) -> String {
        switch WeekSummary.compute(totals: data.totals, caffeineFreeDays: data.caffeineFreeDays, today: now, calendar: calendar) {
        case .calmer(let percent):
            String(localized: "Calmer than last week: \(percent) % less caffeine.")
        case .more(let percent):
            String(localized: "More than last week: \(percent) % more caffeine.")
        case .similar:
            String(localized: "About as much caffeine as last week.")
        case .average(let milligrams):
            String(localized: "So far \(milligrams) mg a day on average.")
        case .empty:
            String(localized: "Nothing logged this week yet.")
        }
    }

    // MARK: Weeks

    private struct Week {
        let index: Int
        let start: Date
        let days: [Date]
    }

    private func weeks(_ data: HistoryData) -> [Week] {
        let today = calendar.startOfDay(for: now)
        let oldest = max(earliestVisibleDay, min(data.firstDay, calendar.date(byAdding: .day, value: -6, to: today) ?? today))
        var days: [Date] = []
        var cursor = today
        while cursor >= oldest {
            days.append(cursor)
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return stride(from: 0, to: days.count, by: 7).map { offset in
            let slice = Array(days[offset..<min(offset + 7, days.count)])
            return Week(index: offset / 7, start: slice.last ?? today, days: slice)
        }
    }

    private func weekTitle(_ week: Week) -> String {
        if week.index == 1 { return String(localized: "Last week") }
        let end = (week.days.first ?? week.start).addingTimeInterval(1)
        return (week.start..<end).formatted(.interval.day().month(.abbreviated))
    }
}

/// Everything the history needs, grouped once per render.
struct HistoryData {
    let entriesByDay: [Date: [ConsumptionEntry]]
    let totals: [Date: Double]
    let caffeineFreeDays: Set<Date>
    let ratingsByDay: [Date: SleepRating]
    let firstDay: Date
    let trackedDays: Set<Date>
    /// The same facts as pure values, for the month view, milestones and insights.
    let records: [Date: DayRecord]

    init(entries: [ConsumptionEntry], zeroDays: [ZeroCaffeineDay], ratings: [SleepRating], defaultLimit: Int, now: Date, calendar: Calendar) {
        let byDay = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.timestamp) }
        entriesByDay = byDay
        totals = byDay.mapValues { $0.reduce(0) { $0 + Double($1.caffeineMg) } }
        caffeineFreeDays = Set(zeroDays.map { calendar.startOfDay(for: $0.dateStamp) })
        ratingsByDay = Dictionary(ratings.map { (calendar.startOfDay(for: $0.dateStamp), $0) }) { first, _ in first }
        trackedDays = Set(byDay.keys).union(caffeineFreeDays)
        firstDay = trackedDays.min() ?? calendar.startOfDay(for: now)
        records = DayRecords.build(
            logged: entries.map { DayRecords.Logged(intake: $0.intake, dailyLimit: $0.dailyLimitAtConsumptionMg) },
            caffeineFreeDays: caffeineFreeDays,
            nights: ratingsByDay.mapValues { NightRecord(quality: $0.quality, durationMinutes: $0.durationMinutes, bedtime: $0.bedtime) },
            defaultLimit: defaultLimit,
            calendar: calendar
        )
    }
}

/// One day: weekday, the day's line, total and the following night (canvas: Verlauf).
struct DayRow: View {
    let day: Date
    let data: HistoryData
    let settings: SettingsSnapshot
    let isToday: Bool
    let now: Date
    let isExpanded: Bool
    let toggle: () -> Void
    let edit: (ConsumptionEntry) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.atmosphere) private var atmosphere
    private var calendar: Calendar { .current }

    private var entries: [ConsumptionEntry] { data.entriesByDay[day] ?? [] }
    private var total: Int { entries.reduce(0) { $0 + $1.caffeineMg } }
    private var isCaffeineFree: Bool { entries.isEmpty && data.caffeineFreeDays.contains(day) }
    private var rating: SleepRating? { data.ratingsByDay[day] }
    private var limit: Int { entries.map(\.dailyLimitAtConsumptionMg).max() ?? settings.dailyLimitMg }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider().overlay(atmosphere.palette.hairline)
            Button(action: toggle) { summaryRow }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(accessibilityLabel))
                .accessibilityHint(Text(isExpanded ? "Collapses the day." : "Shows the drinks of this day."))
                .accessibilityAddTraits(isExpanded ? [.isButton, .isSelected] : [.isButton])
            if isExpanded {
                DayDetail(day: day, entries: entries, isToday: isToday, isCaffeineFree: isCaffeineFree, rating: rating, now: now, edit: edit)
                    .padding(.leading, 52)
                    .padding(.bottom, 14)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var summaryRow: some View {
        let palette = atmosphere.palette
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text(isToday ? String(localized: "Today") : day.formatted(.dateTime.weekday(.abbreviated)))
                    .sans(15, relativeTo: .subheadline, weight: .semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(day.formatted(.dateTime.day().month(.twoDigits)))
                    .sans(12, relativeTo: .caption)
                    .foregroundStyle(palette.ink2)
            }
            .frame(width: 44, alignment: .leading)

            MiniCaffeineLine(model: line, style: .init(palette: palette), showsDot: false)
                .frame(width: 160, height: 38)
                .opacity(entries.isEmpty && !isCaffeineFree ? 0.35 : 1)

            VStack(alignment: .trailing, spacing: 1) {
                Text(totalText)
                    .serif(21, relativeTo: .title3)
                    .foregroundStyle(limit > 0 && total > limit ? palette.alert : (entries.isEmpty && !isCaffeineFree ? palette.ink2 : palette.ink))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                sleepLabel
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(minHeight: 58)
        .contentShape(.rect)
    }

    private var line: CaffeineLineModel {
        let previous = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        let intakes = ((data.entriesByDay[previous] ?? []) + entries).map(\.intake)
        return CaffeineLineModel(
            intakes: intakes,
            window: LineWindow.interval(forCalendarDay: day, calendar: calendar),
            now: isToday ? now : nil,
            settings: settings,
            step: 15 * 60,
            fixedYMax: HistoryView.sharedYMax
        )
    }

    private var totalText: String {
        if isCaffeineFree { return String(localized: "caffeine-free") }
        if entries.isEmpty { return String(localized: "not logged") }
        return "\(total) mg"
    }

    private var sleepText: String {
        let duration = rating?.durationMinutes.map { String(format: "%d:%02d", $0 / 60, $0 % 60) }
        let quality = rating?.quality.map { String(localized: $0.label) }
        let parts = [duration, quality].compactMap { $0 }
        if !parts.isEmpty { return parts.joined(separator: " · ") }
        return isToday ? String(localized: "Night ahead") : String(localized: "Sleep open")
    }

    private var sleepLabel: some View {
        HStack(spacing: 4) {
            ZStack {
                Image(systemName: "moon")
                Image(systemName: "moon.fill").opacity(rating?.quality?.moonOpacity ?? 0)
            }
            .font(.system(size: 10, weight: .semibold))
            Text(sleepText)
                .sans(12, relativeTo: .caption, weight: .semibold)
                .lineLimit(1)
        }
        .foregroundStyle(atmosphere.palette.sleepInk)
    }

    private var accessibilityLabel: String {
        let date = isToday ? String(localized: "Today") : day.formatted(.dateTime.weekday(.wide).day().month(.wide))
        return [date, totalText, sleepText].joined(separator: ", ")
    }
}

/// The opened day: drinks (tap to edit), add a drink, caffeine-free, the night.
private struct DayDetail: View {
    let day: Date
    let entries: [ConsumptionEntry]
    let isToday: Bool
    let isCaffeineFree: Bool
    let rating: SleepRating?
    let now: Date
    let edit: (ConsumptionEntry) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.atmosphere) private var atmosphere

    var body: some View {
        let palette = atmosphere.palette
        VStack(alignment: .leading, spacing: 10) {
            if entries.isEmpty {
                Text(isCaffeineFree ? "Consciously caffeine-free" : "Nothing logged")
                    .sans(13, relativeTo: .footnote)
                    .foregroundStyle(palette.ink2)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(entries) { entry in
                        Button {
                            edit(entry)
                        } label: {
                            HStack(spacing: 10) {
                                Text(Copy.time(entry.timestamp))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.ink2)
                                    .frame(minWidth: 46, alignment: .leading)
                                Text(entry.drinkName)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text(verbatim: "\(entry.caffeineMg) mg")
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(palette.ink2)
                            }
                            .sans(14, relativeTo: .subheadline)
                            .frame(minHeight: 36)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(Text("Edit time and amount."))
                    }
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { actions }
                VStack(alignment: .leading, spacing: 8) { actions }
            }

            if !isToday {
                HStack(spacing: 8) {
                    Text("Night")
                        .sans(13, relativeTo: .footnote, weight: .semibold)
                        .foregroundStyle(palette.sleepInk)
                    ForEach(SleepQuality.allCases) { quality in
                        Button {
                            model.rateNight(day, quality: rating?.quality == quality ? nil : quality)
                        } label: {
                            Text(quality.label)
                        }
                        .buttonStyle(ChipStyle(isSelected: rating?.quality == quality, height: 32))
                        .accessibilityAddTraits(rating?.quality == quality ? [.isSelected] : [])
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        Button {
            let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
            model.pour = AppModel.PourRequest(date: isToday ? nil : noon)
        } label: {
            Label("Add a drink", systemImage: "plus")
        }
        .buttonStyle(ChipStyle(isSelected: false, height: 32))
        if entries.isEmpty {
            Button {
                model.setCaffeineFree(day, !isCaffeineFree)
            } label: {
                Text(isCaffeineFree ? "Not caffeine-free" : "Mark caffeine-free")
            }
            .buttonStyle(ChipStyle(isSelected: false, height: 32))
        }
    }
}

/// Edit time and amount of one entry, or delete it.
struct EntryEditor: View {
    @Bindable var entry: ConsumptionEntry
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.atmosphere) private var atmosphere
    @State private var milligrams = 0
    @State private var date = Date()
    @State private var confirmsDelete = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    PourControl(milligrams: $milligrams, cupHeight: 150)
                    DatePicker("Time", selection: $date, in: ...AppClock.now, displayedComponents: [.date, .hourAndMinute])
                        .sans(15, relativeTo: .subheadline, weight: .semibold)
                    Button("Delete entry", role: .destructive) { confirmsDelete = true }
                        .sans(17, relativeTo: .body, weight: .semibold)
                        .foregroundStyle(atmosphere.palette.alert)
                        .frame(minHeight: 44)
                        .confirmationDialog("Delete this entry?", isPresented: $confirmsDelete, titleVisibility: .visible) {
                            Button("Delete", role: .destructive) {
                                model.delete(entry)
                                dismiss()
                            }
                        }
                }
                .padding(24)
            }
            .navigationTitle(Text(entry.drinkName))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        model.update(entry, milligrams: milligrams, date: date)
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            milligrams = entry.caffeineMg
            date = entry.timestamp
        }
    }
}
