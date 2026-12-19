import BeanlineKit
import CaffeineModel
import SwiftUI

/// "Monat" (REDESIGN § 5.3, § 4.1): filters, a calendar where every day is a mini line with
/// its night, the chosen day opened below, then the streak and milestones.
struct MonthSection: View {
    @Binding var month: Date
    let data: HistoryData
    let now: Date
    let edit: (ConsumptionEntry) -> Void

    @Environment(SettingsStore.self) private var settings
    @Environment(\.atmosphere) private var atmosphere
    @State private var filter: HistoryFilter?
    @State private var selectedDay: Date?

    private var calendar: Calendar { .current }

    var body: some View {
        let months = MonthCalendar.months(from: data.firstDay, through: now, calendar: calendar)
        let rows = MonthCalendar.weeks(ofMonthContaining: month, calendar: calendar).count
        VStack(alignment: .leading, spacing: 0) {
            filters
                .padding(.bottom, 18)
            weekdayHeader
            TabView(selection: $month) {
                ForEach(months, id: \.self) { start in
                    MonthGrid(
                        month: start,
                        records: data.records,
                        settings: settings.snapshot,
                        filter: filter,
                        today: now,
                        selectedDay: $selectedDay
                    )
                    .frame(maxHeight: .infinity, alignment: .top)
                    .tag(start)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: CGFloat(rows) * MonthGrid.rowHeight)
            .padding(.horizontal, -4)
            .animation(.smooth, value: rows)
            .onChange(of: month) { selectedDay = nil }
            filterCount

            if let day = selectedDay {
                DayRow(
                    day: day,
                    data: data,
                    settings: settings.snapshot,
                    isToday: calendar.isDate(day, inSameDayAs: now),
                    now: now,
                    isExpanded: true,
                    toggle: { withAnimation(.smooth) { selectedDay = nil } },
                    edit: edit
                )
                .padding(.top, 14)
                .transition(.opacity)
            }

            MilestonesList(records: data.records, trackedDays: data.trackedDays, now: now)
                .padding(.top, 30)
        }
    }

    // MARK: Filters

    private var filters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(HistoryFilter.allCases) { option in
                    let isSelected = filter == option
                    Button {
                        Haptics.selection()
                        withAnimation(.smooth) { filter = isSelected ? nil : option }
                    } label: {
                        Text(option.label)
                    }
                    .buttonStyle(ChipStyle(isSelected: isSelected, height: 34))
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    /// "4 of 18 days" under the calendar while a filter is on.
    @ViewBuilder
    private var filterCount: some View {
        if let filter {
            let days = data.records.values.filter {
                $0.isTracked && $0.day <= now && MonthCalendar.start(ofMonthContaining: $0.day, calendar: calendar) == month
            }
            let matching = days.filter { filter.matches($0, bedtime: settings.bedtime, calendar: calendar) }.count
            Text("\(matching) of \(days.count) days")
                .sans(13, relativeTo: .footnote, weight: .semibold)
                .foregroundStyle(atmosphere.palette.ink2)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 4)
                .transition(.opacity)
        }
    }

    private var weekdayHeader: some View {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let ordered = (0..<7).map { symbols[(calendar.firstWeekday - 1 + $0) % 7] }
        return HStack(spacing: 0) {
            ForEach(Array(ordered.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .sans(12, relativeTo: .caption, weight: .semibold)
                    .foregroundStyle(atmosphere.palette.ink2)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, -4)
        .padding(.bottom, 6)
        .accessibilityHidden(true)
    }
}

/// One month: a row per week, a cell per day.
private struct MonthGrid: View {
    static let rowHeight: CGFloat = 62

    let month: Date
    let records: [Date: DayRecord]
    let settings: SettingsSnapshot
    let filter: HistoryFilter?
    let today: Date
    @Binding var selectedDay: Date?

    private var calendar: Calendar { .current }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(MonthCalendar.weeks(ofMonthContaining: month, calendar: calendar).enumerated()), id: \.offset) { _, week in
                HStack(spacing: 0) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                        if let day {
                            DayCell(
                                day: day,
                                record: records[day],
                                previous: calendar.date(byAdding: .day, value: -1, to: day).flatMap { records[$0] },
                                settings: settings,
                                filter: filter,
                                today: today,
                                isSelected: selectedDay == day,
                                select: {
                                    Haptics.selection()
                                    withAnimation(.smooth) { selectedDay = selectedDay == day ? nil : day }
                                }
                            )
                        } else {
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
                .frame(height: Self.rowHeight)
            }
        }
    }
}

/// A day of the month: its number, its line (same scale for every day) and its night.
private struct DayCell: View {
    let day: Date
    let record: DayRecord?
    let previous: DayRecord?
    let settings: SettingsSnapshot
    let filter: HistoryFilter?
    let today: Date
    let isSelected: Bool
    let select: () -> Void

    @Environment(\.atmosphere) private var atmosphere
    private var calendar: Calendar { .current }

    private var isFuture: Bool { day > today }
    private var isToday: Bool { calendar.isDate(day, inSameDayAs: today) }
    private var isTracked: Bool { record?.isTracked ?? false }
    private var matches: Bool {
        guard let filter else { return true }
        return filter.matches(record, bedtime: settings.bedtime, calendar: calendar)
    }

    var body: some View {
        let palette = atmosphere.palette
        Button(action: select) {
            VStack(spacing: 3) {
                Text(day.formatted(.dateTime.day()))
                    .sans(12, relativeTo: .caption, weight: .semibold)
                    .monospacedDigit()
                    .foregroundStyle(record?.isOverLimit == true ? palette.alert : (isTracked ? palette.ink : palette.ink2))
                    .frame(minWidth: 24, minHeight: 18)
                    .background {
                        if isToday { Capsule().fill(palette.tabSelection) }
                    }
                if isTracked {
                    MiniCaffeineLine(model: line, style: .init(palette: palette, lineWidth: 1.5), showsDot: false)
                        .frame(height: 18)
                        .padding(.horizontal, 3)
                } else {
                    Color.clear.frame(height: 18)
                }
                moon
                    .frame(height: 9)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.quietFill)
                }
            }
            .padding(.horizontal, 1)
            .padding(.vertical, 2)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .opacity(isFuture ? 0.35 : (matches ? 1 : 0.22))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    @ViewBuilder
    private var moon: some View {
        if let night = record?.night, night.hasData {
            ZStack {
                Image(systemName: "moon")
                Image(systemName: "moon.fill").opacity(night.quality?.moonOpacity ?? 0)
            }
            .font(.system(size: 8, weight: .semibold))
            .foregroundStyle(atmosphere.palette.sleepInk)
        }
    }

    private var line: CaffeineLineModel {
        CaffeineLineModel(
            intakes: (previous?.intakes ?? []) + (record?.intakes ?? []),
            window: LineWindow.interval(forCalendarDay: day, calendar: calendar),
            now: isToday ? today : nil,
            settings: settings,
            step: 30 * 60,
            fixedYMax: HistoryView.sharedYMax
        )
    }

    private var accessibilityText: String {
        var parts = [day.formatted(.dateTime.weekday(.wide).day().month(.wide))]
        if let record, record.isTracked {
            parts.append(record.isCaffeineFree ? String(localized: "caffeine-free") : "\(Int(record.total)) mg")
            if record.isOverLimit { parts.append(String(localized: "over your limit")) }
        } else if !isFuture {
            parts.append(String(localized: "not logged"))
        }
        if let quality = record?.night?.quality {
            parts.append(String(localized: "Night: \(String(localized: quality.label))"))
        }
        return parts.joined(separator: ", ")
    }
}

/// Streak and milestones: reached once, kept for good, said quietly.
private struct MilestonesList: View {
    let records: [Date: DayRecord]
    let trackedDays: Set<Date>
    let now: Date

    @Environment(\.atmosphere) private var atmosphere
    private var calendar: Calendar { .current }

    var body: some View {
        let palette = atmosphere.palette
        let streak = DailyStats.streak(trackedDays: trackedDays, today: now, calendar: calendar)
        let longest = Milestone.longestStreak(in: records, calendar: calendar)
        let reached = Milestone.reached(in: records, calendar: calendar).reversed()
        VStack(alignment: .leading, spacing: 0) {
            Text("Milestones")
                .sans(15, relativeTo: .subheadline, weight: .semibold)
                .foregroundStyle(palette.ink2)
                .padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)
            row {
                Text("\(streak) days in a row")
            } trailing: {
                Text("Longest: \(longest)")
            }
            ForEach(Array(reached), id: \.milestone) { item in
                row {
                    Text(item.milestone.title)
                } trailing: {
                    Text(item.day.formatted(.dateTime.day().month(.abbreviated).year()))
                }
            }
            if let next = Milestone.next(in: records) {
                row {
                    Text(next.milestone.title)
                        .foregroundStyle(palette.ink2)
                } trailing: {
                    Text("\(next.remaining) days to go")
                }
            }
        }
    }

    private func row(@ViewBuilder _ title: () -> some View, @ViewBuilder trailing: () -> some View) -> some View {
        VStack(spacing: 0) {
            Divider().overlay(atmosphere.palette.hairline)
            HStack {
                title()
                    .serif(18, relativeTo: .body)
                Spacer(minLength: 12)
                trailing()
                    .sans(13, relativeTo: .footnote, weight: .semibold)
                    .foregroundStyle(atmosphere.palette.ink2)
            }
            .frame(minHeight: 48)
        }
        .accessibilityElement(children: .combine)
    }
}
