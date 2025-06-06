import SwiftUI
import SwiftData
// import UIKit // Remove this import as its usage is now conditional

struct LogView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ConsumptionEntry.timestamp, order: .reverse) private var entries: [ConsumptionEntry]
    @Query(sort: \SleepRating.dateStamp, order: .reverse) private var sleepRatings: [SleepRating]
    @Query(sort: \ZeroCaffeineDay.dateStamp, order: .reverse) private var zeroDays: [ZeroCaffeineDay]
    
    @AppStorage("dailyLimitMg") private var dailyLimit: Int = 400
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    
    // MARK: - Data Structures
    
    enum DayStatus {
        case tracked(entries: [ConsumptionEntry], totalMg: Int, dailyLimitForDay: Int, sleepQuality: SleepQuality?)
        case zeroCaffeine(sleepQuality: SleepQuality?)
        case untracked(sleepQuality: SleepQuality?)
    }
    
    private struct DailyLog: Identifiable {
        let id: Date
        let date: Date
        let status: DayStatus
    }
    
    // MARK: - Computed Properties
    
    private var dailyLogs: [DailyLog] {
        let calendar = Calendar.current
        
        let allConsumptionDates = entries.map { calendar.startOfDay(for: $0.timestamp) }
        let allSleepDates = sleepRatings.map { $0.dateStamp }
        let allZeroDayDates = zeroDays.map { $0.dateStamp }
        
        let allAvailableDates = Set(allConsumptionDates + allSleepDates + allZeroDayDates)
        
        guard let firstDate = allAvailableDates.min() else {
            // Nothing ever recorded, just show today as untracked.
            let today = calendar.startOfDay(for: Date())
            return [DailyLog(id: today, date: today, status: .untracked(sleepQuality: nil))]
        }

        let startDate = calendar.startOfDay(for: firstDate)
        let endDate = calendar.startOfDay(for: Date())

        var dateRange: [Date] = []
        var currentDate = startDate
        while currentDate <= endDate {
            dateRange.append(currentDate)
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }

        let groupedConsumption = Dictionary(grouping: entries) { entry in
            calendar.startOfDay(for: entry.timestamp)
        }
        let sleepRatingsByDateStamp = Dictionary(grouping: sleepRatings) { $0.dateStamp }
            .compactMapValues { $0.first?.quality }
        let zeroDayStamps = Set(allZeroDayDates)

        return dateRange.reversed().map { date in
            let sleepQuality = sleepRatingsByDateStamp[date]

            if let dayEntries = groupedConsumption[date], !dayEntries.isEmpty {
                let totalMg = dayEntries.reduce(0) { $0 + $1.caffeineMg }
                let dailyLimitForDay = dayEntries.first?.dailyLimitAtConsumptionMg ?? self.dailyLimit
                let status: DayStatus = .tracked(entries: dayEntries, totalMg: totalMg, dailyLimitForDay: dailyLimitForDay, sleepQuality: sleepQuality)
                return DailyLog(id: date, date: date, status: status)
            } else if zeroDayStamps.contains(date) {
                return DailyLog(id: date, date: date, status: .zeroCaffeine(sleepQuality: sleepQuality))
            } else {
                return DailyLog(id: date, date: date, status: .untracked(sleepQuality: sleepQuality))
            }
        }
    }
    
    private var currentStreak: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        let trackedConsumptionDates = Set(entries.map { calendar.startOfDay(for: $0.timestamp) })
        let zeroCaffeineDates = Set(zeroDays.map { $0.dateStamp })
        let allTrackedDates = trackedConsumptionDates.union(zeroCaffeineDates)
        
        var streak = 0
        var currentDate = today
        
        if !allTrackedDates.contains(today) {
             guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return 0 }
             currentDate = yesterday
        }
        
        while allTrackedDates.contains(currentDate) {
            streak += 1
            guard let previousDate = calendar.date(byAdding: .day, value: -1, to: currentDate) else { break }
            currentDate = previousDate
        }
        
        return streak
    }
    
    // MARK: - Body
    
    var body: some View {
        NavigationStack {
            Group {
                if entries.isEmpty && zeroDays.isEmpty && sleepRatings.isEmpty {
                    ContentUnavailableView(
                        "log.empty.title",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("log.empty.description")
                    )
                } else {
                    List {
                        ForEach(dailyLogs) { log in
                            Section {
                                switch log.status {
                                case .tracked(let entries, _, _, _):
                                    ForEach(entries) { entry in
                                        LogEntryRow(entry: entry)
                                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                                Button(role: .destructive) {
                                                    deleteEntry(entry)
                                                } label: {
                                                    Label("log.delete", systemImage: "trash")
                                                }
                                            }
                                    }
                                case .zeroCaffeine:
                                    ZeroCaffeineRow()
                                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                            Button(role: .destructive) {
                                                deleteZeroDay(for: log.date)
                                            } label: {
                                                Label("log.delete", systemImage: "trash")
                                            }
                                        }
                                case .untracked:
                                    UntrackedDayRow(onMarkAsZero: {
                                        markDayAsZeroCaffeine(date: log.date)
                                    })
                                }
                            } header: {
                                DailyLogHeader(date: log.date, status: log.status)
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("log.title")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    StreakView(streak: currentStreak)
                }
            }
        }
    }
    
    // MARK: - User Actions
    
    private func markDayAsZeroCaffeine(date: Date) {
        let zeroDay = ZeroCaffeineDay(dateStamp: date)
        modelContext.insert(zeroDay)
        triggerHapticFeedback()
    }
    
    private func deleteZeroDay(for date: Date) {
        if let dayToDelete = zeroDays.first(where: { Calendar.current.isDate($0.dateStamp, inSameDayAs: date) }) {
            modelContext.delete(dayToDelete)
            triggerHapticFeedback()
        }
    }
    
    private func deleteEntry(_ entry: ConsumptionEntry) {
        modelContext.delete(entry)
        triggerHapticFeedback()
    }
    
    private func triggerHapticFeedback() {
#if canImport(UIKit)
        if hapticFeedbackEnabled {
            let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
            impactFeedback.impactOccurred()
        }
#endif
    }
}

// MARK: - Header View

struct DailyLogHeader: View {
    let date: Date
    let status: LogView.DayStatus
    
    private var totalMg: Int? {
        guard case .tracked(_, let total, _, _) = status else { return nil }
        return total
    }
    
    private var dailyLimitForDay: Int? {
        guard case .tracked(_, _, let limit, _) = status else { return nil }
        return limit
    }
    
    private var sleepQuality: SleepQuality? {
        switch status {
        case .tracked(_, _, _, let quality):
            return quality
        case .zeroCaffeine(let quality):
            return quality
        case .untracked(let quality):
            return quality
        }
    }
    
    var body: some View {
        HStack {
            Text(date, format: .dateTime.weekday(.wide).day().month(.wide).year())
                .font(.headline)
                .foregroundStyle(.primary)
            
            Spacer()
            
            if let sleepQuality = sleepQuality {
                Text(sleepQuality.emoji)
                    .font(.title3)
            }
            
            if let totalMg = totalMg, let dailyLimit = dailyLimitForDay, dailyLimit > 0 {
                HStack(spacing: 6) {
                    Text("\(totalMg) / \(dailyLimit) mg")
                    
                    Image(systemName: totalMg > dailyLimit ? "exclamationmark.triangle.fill" : "star.fill")
                }
                .font(.subheadline)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .foregroundStyle(.white)
                .background(totalMg > dailyLimit ? Color.red : Color.green)
                .clipShape(Capsule())
            }
        }
        .textCase(nil)
        .padding(.vertical, 4)
    }
}

// MARK: - Row Views

struct LogEntryRow: View {
    let entry: ConsumptionEntry
    
    var body: some View {
        HStack {
            Text(timeFormatter.string(from: entry.timestamp))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 50, alignment: .leading)
            
            HStack(spacing: 12) {
                Image(systemName: entry.iconName)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.drinkName)
                        .font(.body)
                    
                    Text("\(entry.caffeineMg) mg")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            Spacer()
        }
        .padding(.vertical, 4)
    }
}

struct ZeroCaffeineRow: View {
    var body: some View {
        HStack {
            Image(systemName: "powersleep")
                .foregroundStyle(.green)
            Text("log.zero.caffeine")
        }
    }
}

struct UntrackedDayRow: View {
    var onMarkAsZero: () -> Void
    
    var body: some View {
        HStack(spacing: 16) {
            Button(action: onMarkAsZero) {
                Label("log.mark.zero", systemImage: "powersleep")
            }
            .buttonStyle(.bordered)
            
            Spacer()
            
            Text("log.untracked.day")
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Toolbar Views

struct StreakView: View {
    let streak: Int
    
    var body: some View {
        HStack {
            Image(systemName: streak > 0 ? "flame.fill" : "flame")
                .foregroundStyle(streak > 0 ? .orange : .secondary)
            Text("\(streak)")
                .font(.headline)
                .foregroundStyle(streak > 0 ? .primary : .secondary)
        }
    }
}

// MARK: - Formatters

private let timeFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.timeStyle = .short
    return formatter
}() 
