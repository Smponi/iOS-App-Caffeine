import SwiftUI
import SwiftData
// import UIKit // Remove this import as its usage is now conditional

struct LogView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ConsumptionEntry.timestamp, order: .reverse) private var entries: [ConsumptionEntry]
    @AppStorage("dailyLimitMg") private var dailyLimit: Int = 400
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    @Query(sort: \SleepRating.dateStamp, order: .reverse) private var sleepRatings: [SleepRating]
    
    // Group entries by day
    private var groupedEntries: [(date: Date, entries: [ConsumptionEntry], totalMg: Int, dailyLimitForDay: Int, sleepQuality: SleepQuality?)] {
        let calendar = Calendar.current
        let groupedConsumption = Dictionary(grouping: entries) { entry in
            calendar.startOfDay(for: entry.timestamp)
        }

        let sleepRatingsByDateStamp = Dictionary(grouping: sleepRatings) { $0.dateStamp }
            .compactMapValues { $0.first?.quality } // Get the first rating if multiple exist for a day (shouldn't happen with .unique)

        // Combine consumption entries with sleep ratings
        var combinedGroupedData: [(date: Date, entries: [ConsumptionEntry], totalMg: Int, dailyLimitForDay: Int, sleepQuality: SleepQuality?)] = []

        let allRelevantDates = Set(groupedConsumption.keys).union(sleepRatingsByDateStamp.keys).sorted(by: >)

        for date in allRelevantDates {
            let dayEntries = groupedConsumption[date] ?? []
            let totalMg = dayEntries.reduce(0) { $0 + $1.caffeineMg }
            // For dailyLimitForDay, we use the limit from the *first* entry of that day.
            // If there are no entries, but there is a sleep rating, this will be 0.
            // This is okay as the limit is tied to consumption.
            let dailyLimitForDay = dayEntries.first?.dailyLimitAtConsumptionMg ?? 0
            let sleepQualityForDay = sleepRatingsByDateStamp[date]

            // We only add to the list if there are consumption entries OR a sleep rating for that day.
            if !dayEntries.isEmpty || sleepQualityForDay != nil {
                 combinedGroupedData.append((
                    date: date,
                    entries: dayEntries,
                    totalMg: totalMg,
                    dailyLimitForDay: dailyLimitForDay,
                    sleepQuality: sleepQualityForDay
                ))
            }
        }
        return combinedGroupedData.sorted { $0.date > $1.date }
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if entries.isEmpty {
                    ContentUnavailableView(
                        "Keine Einträge",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("Deine konsumierten Getränke werden hier angezeigt.")
                    )
                } else {
                    List {
                        ForEach(groupedEntries, id: \.date) { group in
                            Section {
                                ForEach(group.entries) { entry in
                                    LogEntryRow(entry: entry)
                                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                            Button(role: .destructive) {
                                                deleteEntry(entry)
                                            } label: {
                                                Label("Löschen", systemImage: "trash")
                                            }
                                        }
                                }
                            } header: {
                                HStack {
                                    Text(dateFormatter.string(from: group.date))
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    
                                    Spacer()
                                    
                                    if let sleepQuality = group.sleepQuality {
                                        Text(sleepQuality.emoji)
                                            .font(.title3) // A bit larger to stand out
                                    }
                                    
                                    // Chip for daily total and indicator
                                    HStack(spacing: 6) {
                                        Text("\(group.totalMg) / \(group.dailyLimitForDay) mg")
                                        
                                        if group.dailyLimitForDay > 0 { // Show icon only if a limit was set
                                            Image(systemName: group.totalMg > group.dailyLimitForDay ? "exclamationmark.triangle.fill" : "star.fill")
                                        }
                                    }
                                    .font(.subheadline)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .foregroundStyle(.white) // Text and icon color inside the chip
                                    .background(group.totalMg > group.dailyLimitForDay && group.dailyLimitForDay > 0 ? Color.red : Color.green)
                                    .clipShape(Capsule())
                                }
                                .textCase(nil)
                                .padding(.vertical, 4) // Add some padding to the header
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Protokoll")
            .navigationBarTitleDisplayMode(.large)
        }
    }
    
    private func deleteEntry(_ entry: ConsumptionEntry) {
        modelContext.delete(entry)
        
        // Haptic feedback
#if canImport(UIKit)
        if hapticFeedbackEnabled {
            let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
            impactFeedback.impactOccurred()
        }
#endif
    }
}

struct LogEntryRow: View {
    let entry: ConsumptionEntry
    
    var body: some View {
        HStack {
            // Time
            Text(timeFormatter.string(from: entry.timestamp))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 50, alignment: .leading)
            
            // Icon and name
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

// Date formatters
private let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "de_DE")
    formatter.dateFormat = "EEEE, d. MMMM yyyy"
    return formatter
}()

private let timeFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.timeStyle = .short
    return formatter
}() 