import SwiftUI
import SwiftData

struct LogView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor<ConsumptionEntry>(\.timestamp, order: .reverse)])
    private var consumptionEntries: [ConsumptionEntry]

    // Group entries by day
    private var groupedEntries: [Date: [ConsumptionEntry]] {
        Dictionary(grouping: consumptionEntries) { entry in
            Calendar.current.startOfDay(for: entry.timestamp)
        }
    }

    // Sorted array of dates for section headers
    private var sortedDays: [Date] {
        groupedEntries.keys.sorted(by: { $0 > $1 })
    }

    var body: some View {
        NavigationStack {
            if consumptionEntries.isEmpty {
                ContentUnavailableView(
                    "Keine Einträge",
                    systemImage: "list.bullet.clipboard",
                    description: Text("Dein Koffeinkonsum wird hier protokolliert, sobald du Getränke hinzufügst.")
                )
                .navigationTitle("Protokoll")
            } else {
                List {
                    ForEach(sortedDays, id: \.self) { day in
                        Section(header: Text(formatDateHeader(day))) {
                            ForEach(groupedEntries[day] ?? []) { entry in
                                HStack {
                                    Image(systemName: entry.iconName)
                                        .foregroundColor(.secondary) // Subtle icon color
                                        .font(.callout)
                                    VStack(alignment: .leading) {
                                        Text(entry.drinkName)
                                        Text("\(entry.caffeineMg) mg")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Text(entry.timestamp, style: .time)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .onDelete(perform: { indexSet in
                                deleteEntries(at: indexSet, for: day)
                            })
                        }
                    }
                }
                .listStyle(.insetGrouped) // Or .plain, depending on desired Apple feel
                .navigationTitle("Protokoll")
                .toolbar {
                    if !consumptionEntries.isEmpty {
                        EditButton()
                    }
                }
            }
        }
    }

    private func formatDateHeader(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .full // e.g., "Tuesday, May 28, 2024"
        formatter.doesRelativeDateFormatting = true // e.g., "Today", "Yesterday"
        return formatter.string(from: date)
    }

    private func deleteEntries(at offsets: IndexSet, for day: Date) {
        guard let dayEntries = groupedEntries[day] else { return }
        offsets.forEach { index in
            let entryToDelete = dayEntries[index]
            modelContext.delete(entryToDelete)
            triggerHapticFeedback(style: .medium) // Haptic feedback for delete
            // TODO: Optional HealthKit: delete corresponding sample
        }
    }
    
    private func triggerHapticFeedback(style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: ConsumptionEntry.self, FavoriteDrink.self, configurations: config)

    // Sample Data for LogView Preview
    let calendar = Calendar.current
    let today = Date()
    let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
    let dayBeforeYesterday = calendar.date(byAdding: .day, value: -2, to: today)!

    let entry1 = ConsumptionEntry(timestamp: calendar.date(byAdding: .hour, value: -2, to: today)!, drinkName: "Espresso", caffeineMg: 80, iconName: "cup.and.saucer.fill")
    let entry2 = ConsumptionEntry(timestamp: calendar.date(byAdding: .hour, value: -5, to: today)!, drinkName: "Cola", caffeineMg: 40, iconName: "takeoutbag.and.cup.and.straw.fill")
    let entry3 = ConsumptionEntry(timestamp: calendar.date(byAdding: .hour, value: -10, to: yesterday)!, drinkName: "Filterkaffee", caffeineMg: 120, iconName: "mug.fill")
    let entry4 = ConsumptionEntry(timestamp: calendar.date(byAdding: .hour, value: -1, to: dayBeforeYesterday)!, drinkName: "Mate", caffeineMg: 75, iconName: "leaf.fill")
    
    container.mainContext.insert(entry1)
    container.mainContext.insert(entry2)
    container.mainContext.insert(entry3)
    container.mainContext.insert(entry4)

    return NavigationStack {
        LogView()
    }
    .modelContainer(container)
} 